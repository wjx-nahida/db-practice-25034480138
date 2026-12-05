-- 00-test-fixture.sql
-- 文件作用：作为夹具验证数据库逻辑是否正确

use course_selection;
set names utf8mb4;

-- 1.去除旧数据
delete from waitlist     where wait_cour_id between 9000 and 9010;
delete from enrollment   where enroll_cour_id between 9000 and 9010;
delete from schedule     where sch_cour_id between 9000 and 9010;
delete from prerequisite where cur_cour_id between 9000 and 9010;
delete from course_status where cs_id between 9000 and 9010;
delete from course       where cour_id between 9000 and 9010;

-- 2.插入测试数据
insert ignore into dept (dept_id, dept_name) values (9001, '夹具学院（测试专用）');

insert ignore into student (stu_id, stu_name, stu_dept, stu_grade) values
  ('0000000001', '测试学生01', 9001, 2023),
  ('0000000002', '测试学生02', 9001, 2023),
  ('0000000003', '测试学生03', 9001, 2023),
  ('0000000004', '测试学生04', 9001, 2023),
  ('0000000005', '测试学生05', 9001, 2023);

insert ignore into student (stu_id, stu_name, stu_dept, stu_grade)
select lpad(100 + t.n, 10, '0'), concat('满员课学生', lpad(100 + t.n, 4, '0')), 9001, 2023
from (select a.i * 5 + b.j as n
      from (select 0 as i union all select 1 union all select 2
            union all select 3 union all select 4 union all select 5) a
      cross join (select 0 as j union all select 1 union all select 2
                  union all select 3 union all select 4) b
      where a.i * 5 + b.j < 30) t;

insert ignore into teacher (tea_id, tea_name, tea_dept, tea_title) values
  (9101, '夹具教师A', 9001, '教授'),
  (9102, '夹具教师B', 9001, '副教授');

insert ignore into classroom (class_id, class_building, class_capacity) values
  (9101, '夹具楼', 100), (9102, '夹具楼', 100);

-- 时间段全排在周六。常规造数只用了周一到周五，这样不会撞 uk_slot_day_time
insert ignore into timeslot (time_id, time_day, time_start, time_end) values
  (9101, 6, '08:00:00', '09:40:00'),
  (9102, 6, '10:00:00', '11:40:00'),
  (9103, 6, '14:00:00', '15:40:00'),
  (9104, 6, '16:00:00', '17:40:00');

insert into course (cour_id, cour_name, cour_credits, cour_capacity, cour_teacher_id, cour_dept_id) values
  (9001, '夹具-重复选课测试课', 3.0, 30, 9101, 9001),
  (9002, '夹具-满员课',         3.0, 30, 9101, 9001),
  (9003, '夹具-先修课测试课',   3.0, 30, 9102, 9001),
  (9004, '夹具-冲突课A',        2.0, 30, 9101, 9001),
  (9005, '夹具-冲突课B',        2.0, 30, 9102, 9001),
  (9006, '夹具-候补递补测试课', 2.0, 30, 9101, 9001),
  (9010, '夹具-先修基础课',     2.0, 30, 9102, 9001);

-- 先修关系：9003 要求先修 9010（学生 0000000002 没修过 → 测"先修课未通过"）
insert into prerequisite (cur_cour_id, pre_cour_id) values (9003, 9010);

-- 时间冲突：9003和9004处于同一时间段
insert into schedule (sch_cour_id, sch_class_id, sch_time_id, sch_tea_id) values
  (9001, 9101, 9101, 9101),
  (9002, 9101, 9102, 9101),
  (9003, 9102, 9101, 9102),
  (9004, 9101, 9103, 9101),
  (9005, 9102, 9103, 9102),   -- 与 9004 同一时间段
  (9006, 9101, 9104, 9101);

-- 3.测试是否成功拦截冲突

-- 场景 1：学生 1 已选 9001 → 再选就是"已选过"
insert into enrollment (enroll_stu_id, enroll_cour_id, enroll_time, enroll_status)
values ('0000000001', 9001, now(), 'enrolled');

-- 场景 2：9002 塞满 30 人，容量正好 30 → "课程已满"
insert into enrollment (enroll_stu_id, enroll_cour_id, enroll_time, enroll_status)
select lpad(100 + t.n, 10, '0'), 9002, now(), 'enrolled'
from (select a.i * 5 + b.j as n
      from (select 0 as i union all select 1 union all select 2
            union all select 3 union all select 4 union all select 5) a
      cross join (select 0 as j union all select 1 union all select 2
                  union all select 3 union all select 4) b
      where a.i * 5 + b.j < 30) t;

-- 场景 4：学生 3 已选 9004，再选 9005 就撞时间段 → "时间冲突"
insert into enrollment (enroll_stu_id, enroll_cour_id, enroll_time, enroll_status)
values ('0000000003', 9004, now(), 'enrolled');

-- 场景 5：学生 5 已选 9006，退课后名额要让给候补队首 0000000004
insert into enrollment (enroll_stu_id, enroll_cour_id, enroll_time, enroll_status)
values ('0000000005', 9006, now(), 'enrolled');

/* ---------------------------------------------------------------------------
   候补队列：9006 的队首必须是 0000000004（join_time 最早）
   另外放两个人，验证按 join_time 先到先得、不允许插队
   --------------------------------------------------------------------------- */
insert into waitlist (wait_stu_id, wait_cour_id, wait_time, wait_priority) values
  ('0000000004', 9006, '2026-12-01 08:00:00', 1),   -- 队首
  ('0000000001', 9006, '2026-12-01 09:00:00', 1),
  ('0000000002', 9006, '2026-12-01 10:00:00', 1);

/* ---------------------------------------------------------------------------
   统计行：sp_enroll 要先读 course_stats 判满员，夹具课必须有这一行。
   只有 7 门课，用相关子查询够了，不用像造数那样先建中间表。
   --------------------------------------------------------------------------- */
insert into course_status (cs_id, cs_enrolled_count, cs_waited_count)
select cour_id,
       (select count(*) from enrollment e
         where enroll_cour_id = cour_id and enroll_status = 'enrolled'),
       (select count(*) from waitlist where wait_cour_id = cour_id)
from course
where cour_id between 9000 and 9010;

/* ---------------------------------------------------------------------------
   自检：七个场景的现状一目了然
   期望：9001 未满 1 人；9002 满员 30/30；9003 空；9004 1 人；9005 空；
         9006 已选 1 人 + 候补 3 人
   --------------------------------------------------------------------------- */
select cour_id,
       cour_name                    as 课程,
       cour_capacity                as 容量,
       cs_enrolled_count            as 已选,
       cs_waited_count              as 候补,
       cour_capacity - cs_enrolled_count as 余量,
       case when cs_enrolled_count >= cour_capacity then '满员'
            else '正常' end          as 状态
from course join course_status on cs_id = cour_id
where cour_id between 9000 and 9010
order by cour_id;
