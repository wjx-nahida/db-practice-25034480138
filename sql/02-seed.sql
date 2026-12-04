-- 02-seed.sql
-- 文件作用：完成基础的数据插入
-- 运行后效果：11张表都被插入完毕基础数据

use course_selection;
set names utf8mb4;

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
        IF(n <= 12, '', CONCAT('（', n, '系）'))
    ) from seq_num where n <= 50;

-- 2.2.学生表插入
insert into student (stu_id,stu_name,stu_dept,stu_grade)
    select lpad(n,10,'0'),
    concat('学生',lpad(n,5,'0')),
    1 + mod(n - 1,50),
    2021 + mod(n,4),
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