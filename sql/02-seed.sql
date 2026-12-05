-- 02-seed.sql
-- 文件作用：完成基础的数据插入
-- 运行后效果：11张表都被插入完毕基础数据

use course_selection;
set names utf8mb4;

-- 0.清空业务表（先关外键检查，避免删除顺序问题；这样脚本可以反复执行）
set foreign_key_checks = 0;
truncate table course_status;
truncate table waitlist;
truncate table enrollment;
truncate table prerequisite;
truncate table schedule;
truncate table course;
truncate table timeslot;
truncate table classroom;
truncate table teacher;
truncate table student;
truncate table dept;
set foreign_key_checks = 1;

-- 1.构建基础序数表
-- 序数表的作用在于给后面多次插入提供标向，实现一次性插入多条数据的效果
drop table if exists seq_num;
create table seq_num (
  n int not null primary key
) engine = innodb comment = '造数用序号表（脚本内临时对象）';

-- 放开递归深度：20 万行会超过默认的 1000
set session cte_max_recursion_depth = 300000;

insert into seq_num (n)
with recursive seq (n) as (
  select 1                  
  union all
  select n + 1 from seq          
   where n < 200000             
)
select n from seq;

-- 2.插入数据

-- 2.1.院系表插入
insert into dept (dept_name) 
    select concat (
        elt(1 + mod(n - 1,12),
            '计算机学院', '软件学院', '网络空间安全学院', '信息工程学院',
            '电子工程学院', '自动化学院', '机械工程学院', '数学学院',
            '物理学院', '外国语学院', '经济管理学院', '马克思主义学院'),
        if(n <= 12, '', concat('（', n, '系）'))
    ) from seq_num where n <= 50;

-- 2.2.学生表插入
insert into student (stu_id,stu_name,stu_dept,stu_grade)
    select lpad(n,10,'0'),
    concat('学生',lpad(n,5,'0')),
    1 + mod(n - 1,50),
    2021 + mod(n,4)
from seq_num where n <= 41200;

-- 2.3.教师表插入
insert into teacher (tea_name,tea_dept,tea_title)
    select concat('教师',lpad(n,3,'0')),
    1 + mod(n - 1,50),
    elt(1 + mod(n - 1,4),'助教','讲师','副教授','教授')
from seq_num where n <= 500;

-- 2.4.课程表插入
insert into course (cour_id, cour_name, cour_credits, cour_capacity, cour_teacher_id, cour_dept_id)
    select n,
    concat(elt(1 + mod(n - 1, 8), '数据库', '数据结构', '操作系统', '计算机网络',
                                  '高等数学', '线性代数', '大学物理', '程序设计'),
              '（', n, '班）'),
    1 + mod(n, 4),
    300,
    1 + mod(n - 1, 500),
    1 + mod(n - 1, 50)
from seq_num where n <= 1000;

-- 2.5.教室表插入
insert into classroom (class_building, class_capacity)
    select concat(elt(1 + mod(n - 1, 5), 'A', 'B', 'C', 'D', 'E'), '栋教学楼'),
       500 + mod(n, 11) * 20
from seq_num where n <= 100;

-- 2.6.时间段表插入
insert into timeslot (time_day,time_start,time_end)
    select 1 + (n - 1) div 4,
    elt(1 + mod(n - 1,4),'08:00:00', '10:00:00', '14:00:00', '16:00:00'),
    elt(1 + mod(n - 1,4),'09:40:00', '11:40:00', '15:40:00', '17:40:00')
from seq_num where n <= 20;

-- 2.7.排课表插入
-- 按照前面的数据要求，我们可以知道一共有100间教室与20个时间段，正好对应1000个课程需要各上2次
-- 教师上课的课程计算公式为：
--     course_id = teacher_id * 2 - 1 和 course_id = teacher_id * 2
-- 课程的第一次上课时间段与教室计算公式为：
--     time_id = (course_id - 1) mod 20 + 1 
--     classroom_id = (course_id - 1) div 20 + 1
-- 第二次上课的时间段和教室都应该分割总数的一半，保证通过公式不会计算到同一个位置，且位置不会被占用
--     time_id = (course_id - 1 + 10) mod 20 + 1
--     classroom_id = (course_id - 1) div 20 + 51

-- 现在对于time_id为10的时间段推算，验证是否会发生冲突：
-- 10 = (course_id - 1) mod 20 + 1 -> course_id = 20x + 10(x >= 0)
-- 10 = (course_id - 1 + 10) mod 20 + 1 -> course_id = 20x(x >= 0)
-- 由于课程最多只有1000，所以在time_id = 10这个时间内同时上课的班级数量为100
-- 这些课程的编号没有一个会相同，所以不存在同一个课程的两节课在同一时间进行的冲突

-- 这些课程上课的教室分别为：
--     classroom_id = (20x + 10 - 1) div 20 + 1 = (20x + 9) div 20 + 1
--     classroom_id = (20x - 1) div 20 + 51
-- 对于第一次上课的课程，其教室分配从1开始到50，而对于第二次上课的课程，其教室分配从51开始，到100
-- 所以在同一时间内，不存在两个使用同一教室的课程的冲突
-- 班次一：教室 1—50，时间段 1—20
insert into schedule (sch_cour_id, sch_class_id, sch_time_id, sch_tea_id)
select c.n,
       (c.n - 1) div 20 + 1,    -- 第一次上课的教室
       mod(c.n - 1, 20) + 1,    -- 第一次上课的时间
       (c.n - 1) div 2 + 1      -- 课程对应教师的编号
from seq_num c where c.n <= 1000;

-- 班次二：教室 51—100（和班次一错开），时间段错开 10 格
insert into schedule (sch_cour_id, sch_class_id, sch_time_id, sch_tea_id)
select c.n,
       (c.n - 1) div 20 + 51,       -- 第二次上课的教室
       mod(c.n - 1 + 10, 20) + 1,   -- 第二次上课的时间
       (c.n - 1) div 2 + 1
from seq_num c where c.n <= 1000;

-- 2.8.选课记录表插入
-- 我们对于第p条记录，使用 student_id = (p - 1) div 5 + 1来对应各个学生
-- 相邻的五条记录用来表示同一个学生的5门课
-- 而对于学生选择的课程采用下面这个公式计算：
-- course = ((student-1)*37 + k*137) MOD 1000 + 1，k = (p-1) MOD 5
-- 由于137和1000互为质数，所以在0~4范围内不会冲突，不会出现同一个学生选到两门一样的课程的情况

-- 同时，由于上课时间的计算公式为：
--     time_id = (course_id - 1) mod 20 + 1 / (course_id - 1 + 10) mod 20 + 1
--     time_id = ((student_id - 1) * 37 + k * 137) mod 20
--     令 (student_id - 1) mod 20 = a（对于同一学生而言，这是一个固定的常量）
-- k   0    1     2     3     4
-- t1  a   a+17  a+14  a+11  a+8
-- t2 a+10 a+7   a+4   a+1   a+18
-- 它们所处的时间段编号不同，所以不存在同一时间同一学生有两门要上的课程的情况
insert into enrollment (enroll_stu_id, enroll_cour_id, enroll_time, enroll_status, enroll_score)
select lpad((p.n - 1) div 5 + 1, 10, '0')                            as student_id,
       mod(((p.n - 1) div 5) * 37 + mod(p.n - 1, 5) * 137, 1000) + 1 as course_id,
       now() - interval mod(p.n, 50000) minute,                      -- 选课时间散在近 35 天
       if(mod(mod(p.n * 7919, 997), 20) = 0, 'dropped', 'enrolled'),
       if(mod(mod(p.n * 7919, 997), 20) <> 0 and mod(p.n, 7) = 0,
          55 + mod(p.n * 13, 41), null)                              -- 部分记录带成绩 55—95
from seq_num p where p.n <= 200000;

-- 2.8.2.热门课追加插入
insert ignore into enrollment (enroll_stu_id, enroll_cour_id, enroll_time, enroll_status, enroll_score)
select lpad(h.n, 10, '0'),
       20 * mod(h.n, 50) + mod(37 * (h.n - 1) + 5, 20) + 1,
       now() - interval mod(h.n, 30000) minute,
       if(mod(mod(h.n * 7919, 997), 25) = 0, 'dropped', 'enrolled'),
       if(mod(mod(h.n * 7919, 997), 25) <> 0 and mod(h.n, 4) = 0,
          60 + mod(h.n * 7, 36), null)
from seq_num h
where h.n <= 40000
  and mod(h.n, 7) >= mod(mod(h.n, 50), 3);

-- 2.9.先修表插入
-- 为例避免先修表插入可能会造成的环状关系（多个课程互为先修）
-- 所以我们构建先修关系时只会对课程编号比当前课程小的进行构建先修关系
insert ignore into prerequisite (cur_cour_id, pre_cour_id)
select c.n, 1 + mod(c.n * 31 + 7, c.n - 1)
from seq_num c
where c.n between 100 and 999 and mod(c.n, 2) = 0;

-- 2.10.回填课程表
-- 前面我们对于课程容量人数的设置都是固定的300
-- 但是后续又对部分课程进行了扩容，所以现在要进行更新
-- 不过我们并不是直接根据`enrollment`表格进行更新
-- 而是创建一个以课程编号作为主键，还有该课程人数属性的中间表进行转接
-- 因为直接更新效率低，耗时久
drop table if exists tmp_cnt;
create table tmp_cnt (
  course_id int not null primary key,
  cnt       int not null
) engine = innodb comment = '造数中间结果：每门课的已选人数';

insert into tmp_cnt (course_id, cnt)
select enroll_cour_id, count(*) from enrollment where enroll_status = 'enrolled' group by enroll_cour_id;

-- 2.10.1 普通课程：容量 = 已选 + 10~29 的余量（每门课余量不同，看起来自然）
update course c join tmp_cnt t on t.course_id = c.cour_id
set c.cour_capacity = 10 + mod(c.cour_id, 20) + t.cnt;

-- 2.10.2 满员课：课程 1—10，容量正好等于已选人数 -> 测"课程已满"、做退课递补
update course c join tmp_cnt t on t.course_id = c.cour_id
set c.cour_capacity = t.cnt
where c.cour_id between 1 and 10;

-- 2.10.3 差一人满：课程 11—20，容量 = 已选 + 1 -> 超选实验抢最后一个名额
update course c join tmp_cnt t on t.course_id = c.cour_id
set c.cour_capacity = t.cnt + 1
where c.cour_id between 11 and 20;

-- 2.11.填充候补队列表
-- 学生一共有41200名，而前面只对前40000名学生安排了课程，后面的1200名学生是用来实现候补队列的
-- 对于它们加入的时间，不会直接使用now，而是会根据编号减去对应倍率的分钟，实现不同时间插入
-- （时间的最大跨度为70分钟）
insert into waitlist (wait_stu_id, wait_cour_id, wait_time, wait_priority)
select lpad(40000 + w.n, 10, '0'),
       1 + mod(w.n - 1, 10),
       now() - interval (mod(w.n,11) * 7) minute,
       1
from seq_num w where w.n <= 1200;

-- 2.12.填充课程状态表
insert into course_status (cs_id, cs_enrolled_count, cs_waited_count)
select c.cour_id,
       ifnull(e.cnt, 0),
       ifnull(w.cnt, 0)
from course c
left join (select enroll_cour_id, count(*) cnt from enrollment
            where enroll_status = 'enrolled' group by enroll_cour_id) e on e.enroll_cour_id = c.cour_id
left join (select wait_cour_id, count(*) cnt from waitlist group by wait_cour_id) w
       on w.wait_cour_id = c.cour_id;

-- 2.13.自检：证明"计数 = 明细"，并核对退课率与课表冲突
-- 对账：统计表里的已选人数，必须等于明细表里数出来的人数（预期 0 行）
select count(*) as 对账不一致课程数 from (
    select s.cs_id, s.cs_enrolled_count, ifnull(e.c, 0) c
    from course_status s
    left join (select enroll_cour_id, count(*) c from enrollment
                where enroll_status = 'enrolled' group by enroll_cour_id) e
           on e.enroll_cour_id = s.cs_id
    where s.cs_enrolled_count <> ifnull(e.c, 0)) x;

-- 退课率：要求约 5%，预期 11408 条 / 4.87%
select sum(enroll_status = 'dropped') as 已退记录,
       round(100 * sum(enroll_status = 'dropped') / count(*), 2) as 退课率百分比
from enrollment;

-- 课表冲突：同一个学生、同一个时间段有两门以上课（预期 0 组）
select count(*) as 课表冲突组数 from (
    select e.enroll_stu_id, s.sch_time_id, count(*) c
    from enrollment e join schedule s on s.sch_cour_id = e.enroll_cour_id
    where e.enroll_status = 'enrolled'
    group by e.enroll_stu_id, s.sch_time_id having c > 1) t;

-- 行数汇总（对照《数据生成要求》的下限）
select (select count(*) from dept) as 院系, (select count(*) from student) as 学生,
       (select count(*) from teacher) as 教师, (select count(*) from course) as 课程,
       (select count(*) from classroom) as 教室, (select count(*) from timeslot) as 时间段,
       (select count(*) from schedule) as 排课, (select count(*) from enrollment) as 选课记录,
       (select count(*) from prerequisite) as 先修, (select count(*) from waitlist) as 候补,
       (select count(*) from course_status) as 统计;