# MySQL Docker 数据持久化解决方案

## 问题背景

在WSL环境下使用Docker运行MySQL时，原有的 `run-mysql.sh` 脚本存在以下问题：
- 容器删除后数据丢失
- 使用绑定挂载可能导致权限问题
- 缺乏数据完整性检查
- 没有备份机制

## 解决方案

本方案提供了三种改进方法，确保数据持久性和安全性：

### 方案一：Docker Compose（推荐）

使用Docker Compose管理MySQL容器，提供最佳的数据持久化体验。

```bash
# 使用Docker Compose启动（推荐）
./run-mysql-improved.sh compose

# 或者直接使用docker-compose命令
docker-compose up -d
```

#### 优点
- ✅ 使用Docker命名卷，数据独立于容器生命周期
- ✅ 内置健康检查机制
- ✅ 更好的网络和卷管理
- ✅ 环境变量集中管理
- ✅ 支持一键启动/停止

### 方案二：改进版脚本

使用增强的shell脚本，提供更好的错误处理和数据保护。

```bash
# 启动MySQL（自动选择最佳方式）
./run-mysql-improved.sh start

# 停止MySQL
./run-mysql-improved.sh stop

# 重启MySQL
./run-mysql-improved.sh restart

# 查看状态
./run-mysql-improved.sh status
```

#### 新增功能
- ✅ 自动检测和使用Docker Compose
- ✅ 数据完整性验证
- ✅ 自动备份机制
- ✅ 详细的日志输出
- ✅ 改进的错误处理

### 方案三：备份和恢复工具

提供完整的数据库备份、恢复和管理功能。

```bash
# 备份所有数据库
./backup-restore.sh backup

# 备份指定数据库
./backup-restore.sh backup litemall

# 列出所有备份
./backup-restore.sh list

# 恢复数据库
./backup-restore.sh restore backup/20240101_120000/all-databases.sql.gz

# 显示数据库信息
./backup-restore.sh info

# 优化数据库
./backup-restore.sh optimize litemall

# 清理旧备份（默认7天）
./backup-restore.sh cleanup
```

## 数据持久化机制

### Docker命名卷
- `mysql_data`: 存储MySQL数据文件（/var/lib/mysql）
- `mysql_logs`: 存储MySQL日志文件（/var/log/mysql）

### 优势
1. **数据独立于容器**: 即使删除容器，数据卷仍然存在
2. **更好的性能**: Docker卷比绑定挂载性能更好
3. **跨平台兼容**: 在WSL环境下更稳定
4. **易于备份**: 可以使用Docker卷插件进行备份

## 目录结构

```
mysql/
├── conf/
│   └── my.cnf              # MySQL配置文件
├── backup/                   # 备份文件存储目录
├── scripts/                  # 辅助脚本目录
├── docker-compose.yml        # Docker Compose配置
├── run-mysql-improved.sh     # 改进版启动脚本
├── backup-restore.sh         # 备份恢复工具
└── README.md               # 本文档
```

## 配置说明

### Docker Compose配置
```yaml
# 关键配置
volumes:
  mysql_data:      # 数据持久化卷
  mysql_logs:      # 日志卷

healthcheck:       # 健康检查
  test: ["CMD", "mysqladmin", "ping", "-h", "localhost"]
  interval: 10s
  timeout: 5s
  retries: 5
```

### MySQL配置优化
```ini
# conf/my.cnf
[mysqld]
# 基本配置
wait_timeout=1814400
max_allowed_packet = 100M
default-time_zone = '+8:00'
character-set-server=utf8mb4
collation-server=utf8mb4_unicode_ci

# 性能优化
innodb_buffer_pool_size = 1G
innodb_log_file_size = 256M
innodb_flush_log_at_trx_commit = 1

# 日志配置
log_error = /var/log/mysql/error.log
slow_query_log = 1
slow_query_log_file = /var/log/mysql/slow.log
long_query_time = 2
```

## 使用方法

### 1. 首次部署
```bash
# 给脚本添加执行权限
chmod +x run-mysql-improved.sh backup-restore.sh

# 启动MySQL（推荐方式）
./run-mysql-improved.sh start

# 验证部署
./run-mysql-improved.sh status
./backup-restore.sh info
```

### 2. 日常维护
```bash
# 定期备份
./backup-restore.sh backup

# 清理旧备份（保留30天）
./backup-restore.sh cleanup 30

# 数据库优化
./backup-restore.sh optimize litemall
```

### 3. 数据恢复
```bash
# 查看可用备份
./backup-restore.sh list

# 恢复数据
./backup-restore.sh restore backup/20240101_120000/all-databases.sql.gz
```

## 故障排除

### 常见问题

1. **容器无法启动**
   ```bash
   # 查看日志
   docker logs mysql
   
   # 检查数据卷
   docker volume inspect mysql_data
   ```

2. **权限问题**
   ```bash
   # 检查目录权限
   ls -la ./conf ./backup
   
   # 重新设置权限
   chmod -R 755 ./conf ./backup
   ```

3. **数据连接失败**
   ```bash
   # 检查容器状态
   docker ps | grep mysql
   
   # 检查健康状态
   docker inspect --format='{{.State.Health.Status}}' mysql
   ```

### WSL特殊问题

1. **文件系统性能**
   - 将Docker数据存储在WSL文件系统中，而不是Windows文件系统
   - 使用Docker命名卷避免绑定挂载的性能问题

2. **权限映射**
   - Docker命名卷自动处理权限问题
   - 避免复杂的Windows-Linux权限映射

## 最佳实践建议

1. **定期备份**: 设置定时任务进行自动备份
2. **监控健康**: 使用健康检查监控数据库状态
3. **版本控制**: 将配置文件纳入版本控制
4. **文档记录**: 记录所有配置变更和操作步骤
5. **测试恢复**: 定期测试数据恢复流程

## 迁移指南

### 从旧脚本迁移
```bash
# 1. 使用旧脚本备份数据
./run-mysql.sh start
./backup-restore.sh backup

# 2. 停止旧容器
docker stop mysql
docker rm mysql

# 3. 使用新方案启动
./run-mysql-improved.sh start

# 4. 验证数据完整性
./backup-restore.sh info
```

## 总结

本解决方案通过以下方式解决了数据丢失问题：

1. **使用Docker命名卷**: 数据独立于容器生命周期
2. **实施自动备份**: 定期备份防止数据丢失
3. **添加完整性检查**: 验证数据状态和一致性
4. **改进错误处理**: 更好的异常处理和日志记录
5. **提供多种方案**: 适应不同的使用场景

推荐使用Docker Compose方案，它提供了最完整和可靠的数据持久化解决方案。