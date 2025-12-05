# MySQL Docker Windows PowerShell 脚本使用指南

## 概述

本项目提供了在Windows环境下使用PowerShell管理MySQL Docker容器的完整解决方案。这些脚本替代了原有的bash脚本，使得Windows用户可以直接在PowerShell中执行数据库管理操作。

## 脚本列表

### 1. `init-directories.ps1` - 目录初始化脚本
初始化MySQL Docker所需的所有目录结构和配置文件。

**使用方法:**
```powershell
# 初始化所有目录和配置文件
.\init-directories.ps1

# 验证目录结构
.\init-directories.ps1 validate

# 查看当前状态
.\init-directories.ps1 status

# 显示帮助信息
.\init-directories.ps1 help
```

### 2. `run-mysql.ps1` - MySQL容器管理脚本
管理MySQL Docker容器的启动、停止、重启等操作。

**使用方法:**
```powershell
# 启动MySQL容器（自动选择最佳方式）
.\run-mysql.ps1 start

# 停止MySQL容器
.\run-mysql.ps1 stop

# 重启MySQL容器
.\run-mysql.ps1 restart

# 查看容器状态
.\run-mysql.ps1 status

# 手动备份数据库
.\run-mysql.ps1 backup

# 清理旧备份文件
.\run-mysql.ps1 cleanup

# 使用Docker Compose启动
.\run-mysql.ps1 compose
```

### 3. `backup-restore.ps1` - 备份恢复脚本
提供数据库的备份、恢复和管理功能。

**使用方法:**
```powershell
# 备份所有数据库
.\backup-restore.ps1 backup

# 备份指定数据库
.\backup-restore.ps1 backup litemall

# 从备份文件恢复
.\backup-restore.ps1 restore .\backup\20241201_120000\all-databases.sql.gz

# 列出所有备份
.\backup-restore.ps1 list

# 显示数据库信息
.\backup-restore.ps1 info

# 优化数据库
.\backup-restore.ps1 optimize litemall

# 清理30天前的备份
.\backup-restore.ps1 cleanup 30
```

## 快速开始

### 1. 初始化环境
```powershell
# 首先初始化目录结构
.\init-directories.ps1
```

### 2. 启动MySQL容器
```powershell
# 启动MySQL容器
.\run-mysql.ps1 start
```

### 3. 验证安装
```powershell
# 查看容器状态
.\run-mysql.ps1 status

# 显示数据库信息
.\backup-restore.ps1 info
```

## 配置说明

### 环境变量配置
编辑 `.env` 文件来配置MySQL参数：
```
MYSQL_ROOT_PASSWORD=root
MYSQL_USER=kkkqkx
MYSQL_PASSWORD=1234567kk
MYSQL_DATABASE=litemall
```

### MySQL配置
编辑 `conf/my.cnf` 文件来自定义MySQL配置。

### Docker Compose配置
编辑 `docker-compose.yml` 文件来自定义容器配置。

## 目录结构

```
mysql/
├── conf/                    # MySQL配置文件目录
│   └── my.cnf              # MySQL主配置文件
├── data/                    # MySQL数据目录（本地挂载）
├── logs/                    # MySQL日志目录
├── backup/                  # 数据库备份目录
├── scripts/                 # 自定义脚本目录
├── tmp/                     # 临时文件目录
├── .env                     # 环境变量文件
├── docker-compose.yml       # Docker Compose配置文件
├── init-directories.ps1     # 目录初始化脚本
├── run-mysql.ps1           # MySQL容器管理脚本
├── backup-restore.ps1      # 备份恢复脚本
└── README.md               # 使用说明
```

## 数据库连接信息

- **主机**: localhost
- **端口**: 3306
- **用户名**: kkkqkx
- **密码**: 1234567kk
- **数据库**: litemall
- **root密码**: root

## 备份策略

- 备份文件存储在 `./backup/` 目录
- 备份文件自动压缩为 `.gz` 格式
- 默认保留最近7天的备份文件
- 支持全库备份和单库备份

## 故障排除

### 1. Docker未安装或未运行
确保Docker Desktop已安装并正在运行：
```powershell
docker --version
docker info
```

### 2. 权限问题
如果遇到权限问题，请以管理员身份运行PowerShell。

### 3. 端口冲突
如果3306端口被占用，可以修改 `docker-compose.yml` 中的端口映射。

### 4. 数据卷问题
查看数据卷状态：
```powershell
docker volume ls
docker volume inspect mysql_data
```

## 高级功能

### 自定义MySQL配置
编辑 `conf/my.cnf` 文件，然后重启容器：
```powershell
.\run-mysql.ps1 restart
```

### 数据库优化
定期优化数据库以提高性能：
```powershell
.\backup-restore.ps1 optimize litemall
```

### 定时备份
可以使用Windows任务计划程序设置定时备份任务。

## 安全建议

1. **修改默认密码**: 在生产环境中务必修改默认的数据库密码
2. **定期备份**: 设置自动备份策略
3. **网络安全**: 不要在生产环境中暴露3306端口
4. **数据加密**: 考虑对敏感数据进行加密

## 更新日志

### v1.0.0 (2024-12-01)
- 初始版本发布
- 支持PowerShell环境下的MySQL Docker管理
- 提供完整的备份恢复功能
- 支持Docker Compose和传统Docker命令

## 支持与反馈

如有问题或建议，请通过以下方式反馈：
- 检查脚本输出中的错误信息
- 查看Docker容器日志: `docker logs mysql`
- 确保所有依赖项都已正确安装

---

**注意**: 这些脚本专为Windows PowerShell环境设计，不适用于Linux/macOS的bash环境。