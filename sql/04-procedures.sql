-- 04-procedures.sql
-- 文件作用：实现实训要求的几个存储结构

use course_selection;
set names utf8mb4;

-- 1.sp_enroll(in p_stu_id char(10),in p_cour_id int)
-- 为一个学生添加一门课程
-- 进行5项校验，只要其中一项不通过就抛出异常
drop procedure if exists sp_enroll;
delimiter //
create procedure sp_enroll(in p_stu_id char(10),in p_cour_id int)
begin
    declare p_capacity int default null;
    declare p_enroll int default null;
    declare p_status varchar(10) default null;
    declare p_cnt int default 0;

    declare exit handler for sqlexception
    begin
        rollback;
        resignal;
    end;

    start transaction;
    -- 校验一：判断传入的`p_cour_id`是否存在，并对课程容量以及当前已选人数两个变量进行赋值
    select cour_capacity,cs_enrolled_count into p_capacity,p_enroll 
    from course join course_status on cour_id = cs_id 
    where cour_id = p_cour_id;

    if p_capacity is null then
        signal sqlstate '45000' set message_text = '课程不存在';
    end if;

    -- 校验二：判断当前已选人数是否小于课程容量
    if p_capacity <= p_enroll then
        signal sqlstate '45000' set message_text = '课程已满';
    end if;

    -- 校验三：判断是否有重复选课的情况发生
    select enroll_status into p_status from enrollment 
    where enroll_cour_id = p_cour_id and enroll_stu_id = p_stu_id;

    if p_status = 'enrolled' then
        signal sqlstate '45000' set message_text = '已选过';
    end if;

    -- 校验四：判断该生所选课程是否和已选课程的时间冲突
    -- s1为选择的课程，s2为已经选择过的课程
    select count(*) into p_cnt from
    schedule s1 join schedule s2 on s1.sch_time_id = s2.sch_time_id
    join enrollment e on enroll_cour_id = s2.sch_cour_id
    where s1.sch_cour_id = p_cour_id and enroll_stu_id = p_stu_id 
    and enroll_status = 'enrolled' and s2.sch_cour_id <> p_cour_id;

    if p_cnt > 0 then
        signal sqlstate '45000' set message_text = '选课时间冲突';
    end if;

    -- 校验五：判断该课程的先修课是否通过
    select count(*) into p_cnt from prerequisite 
    where cur_cour_id = p_cour_id and not exists 
    (select 1 from enrollment 
    where enroll_stu_id = p_stu_id and enroll_cour_id = pre_cour_id 
    and enroll_status = 'enrolled' and enroll_score >= 60);

    if p_cnt > 0 then
        signal sqlstate '45000' set message_text = '先修课未通过';
    end if;

    -- 原子性操作，插入到`course_status`表中
    update course_status set cs_enrolled_count = cs_enrolled_count + 1 
    where cs_id = p_cour_id 
    and cs_enrolled_count < (select cour_capacity from course where cour_id = p_cour_id);

    if row_count() = 0 then
        signal sqlstate '45000' set message_text = '课程已满，最后的名额被别人获取';
    end if;

    -- 写入到选课记录中
    if p_status = 'dropped' then
        update enrollment set enroll_status = 'enrolled',enroll_time = now(),enroll_score = null
        where enroll_stu_id = p_stu_id and enroll_cour_id = p_cour_id;
    else
        insert into enrollment (enroll_stu_id,enroll_cour_id,enroll_time,enroll_status)
        values (p_stu_id,p_cour_id,now(),'enrolled');
    end if;

    commit;
end //
delimiter ;

-- 2.sp_drop(in p_stu_id char(10),in p_cour_id int)
-- 给一个学生办理退课业务
-- 该学生退课后，如果该课程的候补队列有学生，就将其加入到课程中
drop procedure if exists sp_drop;
delimiter //
create procedure sp_drop(in p_stu_id char(10),in p_cour_id int)
begin
    declare p_status varchar(10) default null;
    declare p_wait_id int default null;
    declare p_head char(10) default null;
    declare p_conflict int default 0;
    declare p_i int default 0;
    declare p_done int default 0;

    declare exit handler for sqlexception
    begin
        rollback;
        resignal;
    end;

    start transaction;

    -- 1.获取要去除的学生的状态（判断是否存在）
    select enroll_status into p_status from enrollment
    where enroll_stu_id = p_stu_id and enroll_cour_id = p_cour_id;

    if p_status is null or p_status <> 'enrolled' then
        signal sqlstate '45000' set message_text = '没有可以退选的课程';
    end if;

    -- 2.去除的数据存在，正式去除
    update enrollment set enroll_status = 'dropped',enroll_score = null
    where enroll_cour_id = p_cour_id and enroll_stu_id = p_stu_id;

    update course_status set cs_enrolled_count = cs_enrolled_count - 1
    where cs_id = p_cour_id and cs_enrolled_count > 0;

    -- 3.进行候补（循环查找）
    while p_i < 20 and p_done = 0 do
        set p_wait_id = null;
        set p_head = null;
        -- 4.按照优先级、等待时间、等待ID这三项进行排序，选择候补同一课程的学生
        --   这里如果前面一次循环有选择到上课冲突的学生，就会跳过前`p_i`行，顺势给下一个学生
        select wait_id,wait_stu_id into p_wait_id,p_head from waitlist
        where wait_cour_id = p_cour_id
        order by wait_priority,wait_time,wait_id
        limit 1 offset p_i;
        -- 5.如果候补队列对于该课程并没有学生等待，那么直接退出即可（标记`p_done`为2）
        if p_wait_id is null then
            set p_done = 2;
        else
            -- 6.判断要进行候补的学生上课是否会冲突
            select count(*) into p_conflict from schedule s1 
            join schedule s2 on s1.sch_time_id = s2.sch_time_id
            join enrollment on enroll_cour_id = s2.sch_cour_id
            where s1.sch_cour_id = p_cour_id and enroll_stu_id = p_head and enroll_status = 'enrolled';
            -- 7.冲突就会在下一次循环中跳过该行
            if p_conflict > 0 then
                set p_i = p_i + 1;
            else
                -- 8.将该学生信息从候补队列中删除
                delete from waitlist where wait_id = p_wait_id;
                -- 9.在课程统计表中对于该课程的候补人数和上课人数进行更新
                update course_status set cs_waited_count = cs_waited_count - 1
                where cs_id = p_cour_id and cs_waited_count > 0;

                update course_status set cs_enrolled_count = cs_enrolled_count + 1
                where cs_id = p_cour_id;
                -- 10.判断该生的上课信息是否之前已存在，如果存在就更新，否则就插入
                if exists (select 1 from enrollment 
                            where enroll_stu_id = p_head and enroll_cour_id = p_cour_id) then
                    update enrollment set enroll_status = 'enrolled' ,enroll_time = now(),enroll_score = null
                    where enroll_stu_id = p_head and enroll_cour_id = p_cour_id;
                else
                    insert into enrollment (enroll_stu_id,enroll_cour_id,enroll_time,enroll_status)
                    values (p_head,p_cour_id,now(),'enrolled');
                end if;

                set p_done = 1;
            end if;
        end if;
    end while;

    commit;
end //
delimiter ;

-- 3.sp_waitlist(in p_stu_id char(10),in p_cour_id int,in p_priority int)
-- 将一个学生添加到候补队列中
drop procedure if exists sp_waitlist;
delimiter //
create procedure sp_waitlist(in p_stu_id char(10),in p_cour_id int,in p_priority int)
begin
    declare p_exist int default 0; 
    declare p_status varchar(10) default null;

    declare exit handler for sqlexception
    begin
        rollback;
        resignal;
    end;

    start transaction;

    -- 1.校验需要加入的候补队列对应的课程是否存在
    select count(*) into p_exist from course
    where cour_id = p_cour_id;

    if p_exist = 0 then
        signal sqlstate '45000' set message_text = '课程不存在';
    end if;
    -- 2.校验该学生是否已经在该课程中
    select enroll_status into p_status from enrollment
    where enroll_cour_id = p_cour_id and enroll_stu_id = p_stu_id;

    if p_status = 'enrolled' then
        signal sqlstate '45000' set message_text = '已加入该课程';
    end if;
    -- 3.校验该学生是否已经加入过候补队列
    select count(*) into p_exist from waitlist
    where wait_cour_id = p_cour_id and wait_stu_id = p_stu_id;

    if p_exist > 0 then
        signal sqlstate '45000' set message_text = '已加入该课程候补';
    end if;
    -- 4.正式将其加入到候补队列中
    insert into waitlist (wait_stu_id,wait_cour_id,wait_time,wait_priority)
    values (p_stu_id,p_cour_id,now(),p_priority);

    update course_status set cs_waited_count = cs_waited_count + 1
    where cs_id = p_cour_id;

    commit;
end //
delimiter ;