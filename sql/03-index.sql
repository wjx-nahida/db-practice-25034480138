-- 03-index.sql
-- 文件作用：构建索引
-- 运行后效果：

use course_selection;
set names utf8mb4;

-- 1.构建查询某个学生加入的课程的编号的索引
-- 对`enrollment`表添加索引
-- 以`enroll_stu_id`、`enroll_status`、`enroll_cour_id`构建复合索引
create index idx_enroll_stu_sta_cour on enrollment (enroll_stu_id,enroll_status,enroll_cour_id);

-- 2.构建查询某个课程的所有学生的索引
-- 对`enrollment`表添加索引
-- 以`enroll_cour_id`、`enroll_status`、`enroll_time`、`enroll_stu_id`构建复合索引
create index idx_enroll_cour_status_time_stu 
on enrollment (enroll_cour_id,enroll_status,enroll_time,enroll_stu_id);

-- 3.构建查询候补队列中某个课程下一个候补的学生的索引
-- 对`waitlist`表添加索引
-- 以`wait_cour`、`wait_priority`、`wait_time`构建复合索引
create index idx_wait_cour_priority_time 
on waitlist (wait_cour_id,wait_priority,wait_time);

-- 4.构建查询加入课程人数的索引
-- 对`course_status`表添加索引
-- 以`cs_enrolled_count`构建索引
create index idx_cs_enroll on course_status (cs_enrolled_count);