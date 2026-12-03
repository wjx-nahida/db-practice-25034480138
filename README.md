# 数据库原理实训周 · 高并发选课与排课系统（数据库部分）

> 提交人：吴佳鑫　计算机25-1　25034480138
> 课程：《数据库原理》实训周（课程设计）　数据库：MySQL 8.0

操作流程（读代码顺序、每天做什么、Git 提交节奏）见 [`docs/00-实训操作手册.md`](docs/00-实训操作手册.md)，设计思路见 `docs/01`—`docs/11`，SQL 的逐句讲解见 [`sql-notes/`](sql-notes/README.md)。

完成选课与排课系统的数据库部分：E-R 建模、关系模式与规范化、建库建表、批量造数、索引优化、存储过程与触发器、并发控制、权限与备份恢复。不做图形界面，验收方式是调用存储过程、查询视图、核对数据。

------

## 1. 环境信息

| 项         | 值                                                           |
| ---------- | ------------------------------------------------------------ |
| 数据库版本 | MySQL 8.0.28（Community Server，InnoDB）                     |
| 端口       | 默认 3306（本机验证用的实例跑在 3307，见下方说明）           |
| 库名       | `course_selection`                                           |
| 字符集     | `utf8mb4` / `utf8mb4_0900_ai_ci`                             |
| 关键配置   | `log_bin=mysql-bin`、`binlog_format=ROW`、`innodb_buffer_pool_size=256M`（时间点恢复实验必需） |
| 客户端     | MySQL 命令行客户端（GUI 可用 MySQL Workbench / Navicat 看执行计划） |

`my.ini` 里与本项目相关的配置（追加到 `[mysqld]`）：

```ini
character-set-server = utf8mb4
collation-server     = utf8mb4_0900_ai_ci
server-id            = 1
log_bin              = mysql-bin
binlog_format        = ROW
expire_logs_days     = 7
```

> 本次所有实验与证据，是在一个 **MySQL 8.0.28 免安装实例**（端口 3307）上跑出来的：同一份脚本、同一个版本，`SELECT VERSION()` 与 `@@log_bin` 的输出都记在证据文件首行。换到 3306 只需改连接参数，脚本不含任何硬编码端口。