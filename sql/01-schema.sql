-- 01-schema.sql
-- 文件作用：建立数据库以及数据库中的表格
-- 运行后效果：完成基础的数据库`course-selection`的构建以及该数据库中11张表格的结构建立

-- 1.构建数据库（不存在就创建）
create database if not exists course_selection
    default character set utf8mb4
    default collate utf8mb4_0900_ai_ci;

-- 2.使用数据库
use course_selection;

-- 3.将原有的数据进行清空
set names utf8mb4;
set foreign_key_checks = 0;

drop table if exists course_status;
drop table if exists waitlist;
drop table if exists enrollment;
drop table if exists prerequisite;
drop table if exists schedule;
drop table if exists course;
drop table if exists timeslot;
drop table if exists classroom;
drop table if exists teacher;
drop table if exists student;
drop table if exists dept;

set foreign_key_checks = 1;

-- 4.创建表格

-- 4.1.院系表
-- 属性：院系编号（主键）、院系名称
create table dept (
    dept_id int not null auto_increment comment '院系编号',
    dept_name varchar(50) not null comment '院系名称',
    primary key (dept_id),
    unique key uni_dept_name (dept_name)
) engine = InnoDB comment = '院系';

-- 4.2.学生表
-- 属性：学号（主键）、姓名、所属院系编号、入学年份
-- 正确性检验：学号是否为10位长、入学年份是否合法
create table student (
    stu_id char(10) not null comment '学号',
    stu_name varchar(20) not null comment '姓名',
    stu_dept int not null comment '所属院系',
    stu_grade int not null comment '入学年份',
    primary key (stu_id),
    constraint fk_stu_dept foreign key (stu_dept) references dept (dept_id),
    constraint ck_stu_id check (char_length(stu_id) = 10),
    constraint ck_stu_grade check (stu_grade between 1900 and 2200)
) engine = InnoDB comment = '学生表';

-- 4.3.教师表
-- 属性：教师编号（主键）、姓名、所属院系、职称
-- 正确性检验：职称是否在范围内
create table teacher (
    tea_id int not null auto_increment comment '教师编号',
    tea_name varchar(20) not null comment '教师姓名',
    tea_dept int not null comment '所属院系',
    tea_title varchar(5) not null comment '职称',
    primary key (tea_id),
    constraint fk_tea_dept foreign key (tea_dept) references dept (dept_id),
    constraint ck_tea_title check (tea_title in ('助教','讲师','副教授','教授'))
) engine = InnoDB comment = '教师表';

-- 4.4.课程表
-- 属性：课程编号（主键）、名称、学分、容纳人数、主讲老师、所属院系
-- 正确性检验：学分数值合法、容纳人数合理
create table course (
    cour_id int not null comment '课程编号',
    cour_name varchar(30) not null comment '课程名称',
    cour_credits decimal(3,1) not null comment '课程学分',
    cour_capacity int not null comment '课程最大可容纳人数',
    cour_teacher_id int not null comment '主讲老师编号',
    cour_dept_id int not null comment '所属院系编号',
    primary key (cour_id),
    constraint fk_cour_teacher foreign key (cour_teacher_id) references teacher (tea_id),
    constraint fk_cour_dept foreign key (cour_dept_id) references dept (dept_id),
    constraint ck_cour_credits check (cour_credits > 0),
    constraint ck_cour_capacity check (cour_capacity > 0)
) engine = InnoDB comment '课程表';

-- 4.5.教室表
-- 属性：教室编号（主键）、所属楼、教室容量
-- 正确性检验：教室容量是否合法
create table classroom (
    class_id int not null auto_increment comment '教室编号',
    class_building varchar(20) not null comment '教学楼',
    class_capacity int not null comment '教室最大可容纳人数上限',
    primary key (class_id),
    constraint ck_class_capacity check (class_capacity > 0)
) engine = InnoDB comment = '教室表';

-- 4.6.时间段表
-- 属性：时间段编号（主键）、星期、开始时间、结束时间
-- 正确性检验：星期是否在范围内、结束时间大于开始时间
create table timeslot (
    time_id int not null auto_increment comment '时间段编号',
    time_day int not null comment '星期',
    time_start time not null comment '开始时间',
    time_end time not null comment '结束时间',
    primary key (time_id),
    constraint ck_start_end check (time_end > time_start),
    constraint ck_day check (time_day between 1 and 7)
) engine = InnoDB comment = '时间段表';

-- 4.7.排课表
-- 属性：排课编号、课程、教室、时间段、授课老师
create table schedule (
    sch_id int not null auto_increment comment '排课编号',
    sch_cour_id int not null comment '课程编号',
    sch_class_id int not null comment '教室编号',
    sch_time_id int not null comment '时间段编号',
    sch_tea_id int not null comment '授课老师编号',
    primary key (sch_id),
    unique key uni_cour_time (sch_cour_id,sch_time_id),
    unique key uni_class (sch_class_id,sch_time_id),
    unique key uni_tea (sch_tea_id,sch_time_id),
    constraint fk_sch_cour foreign key (sch_cour_id) references course (cour_id),
    constraint fk_sch_class foreign key (sch_class_id) references classroom (class_id),
    constraint fk_sch_time foreign key (sch_time_id) references timeslot (time_id),
    constraint fk_sch_tea foreign key (sch_tea_id) references teacher (tea_id)
) engine = InnoDB comment = '排课表';

-- 4.8.选课记录表
-- 属性：记录编号、学生、课程、时间、状态、成绩
-- 正确性检验：状态是否在范围内、分数是否合法
create table enrollment (
    enroll_id int not null auto_increment comment '选课记录编号',
    enroll_stu_id char(10) not null comment '学生编号',
    enroll_cour_id int not null comment '课程编号',
    enroll_time datetime not null comment '选课时间',
    enroll_status varchar(10) not null comment '选课状态',
    enroll_score decimal(5,2) comment '成绩',
    primary key (enroll_id),
    unique key uni_enroll_stu_cour (enroll_stu_id,enroll_cour_id),
    constraint fk_enroll_stu foreign key (enroll_stu_id) references student (stu_id),
    constraint fk_enroll_cour foreign key (enroll_cour_id) references course (cour_id),
    constraint ck_enroll_status check (enroll_status in ('enrolled','dropped')),
    constraint ck_enroll_score check (enroll_score is null or enroll_score between 0 and 100),
    constraint ck_enroll_dropped_no_score check (enroll_status = 'enrolled' or enroll_score is null)
) engine = InnoDB comment = '选课记录表';

-- 4.9.先修关系表
-- 属性：先修课程、当前课程
-- 正确性检验：两个课程不相同
create table prerequisite (
    pre_cour_id int not null comment '先修课程编号',
    cur_cour_id int not null comment '当前课程编号',
    primary key (cur_cour_id,pre_cour_id),
    constraint fk_pre_cour foreign key (pre_cour_id) references course (cour_id),
    constraint fk_cur_cour foreign key (cur_cour_id) references course (cour_id),
    constraint ck_pre_cur check (pre_cour_id <> cur_cour_id)
) engine = InnoDB comment = '先修关系表';

-- 4.10.候补队列表
-- 属性：候补编号、学生、进行候补的课程、加入时间、优先级
create table waitlist (
    wait_id int not null auto_increment comment '候补编号',
    wait_stu_id char(10) not null comment '候补学生编号',
    wait_cour_id int not null comment '候补课程编号',
    wait_time datetime not null comment '加入候补时间',
    wait_priority int not null comment '候补优先级',
    primary key (wait_id),
    unique key uni_wait_stu_cour (wait_stu_id,wait_cour_id),
    constraint fk_stu_id foreign key (wait_stu_id) references student (stu_id),
    constraint fk_cour_id foreign key (wait_cour_id) references course (cour_id),
    constraint ck_wait_pri check (wait_priority > 0)
) engine = InnoDB comment = '候选队列表';

-- 4.11.课程统计表
-- 属性：课程、已选人数、候补人数
-- 正确性检验：已选人数合法、候补人数合法
create table course_status (
    cs_id int not null comment '课程编号',
    cs_enrolled_count int not null default 0 comment '已选人数',
    cs_waited_count int not null default 0 comment '候补人数',
    primary key (cs_id),
    constraint fk_cs_id foreign key (cs_id) references course (cour_id),
    constraint ck_cs_enrolled check (cs_enrolled_count >= 0),
    constraint ck_cs_waited check (cs_waited_count >= 0)
) engine = InnoDB comment = '课程统计表';