# MySQL Docker Windows PowerShell 脚本使用示例

# 1. 初始化环境
Write-Host "步骤1: 初始化MySQL Docker环境..." -ForegroundColor Green
.\init-directories.ps1 init

# 2. 检查环境状态
Write-Host "`n步骤2: 检查环境状态..." -ForegroundColor Green
.\init-directories.ps1 status

# 3. 显示所有脚本的使用帮助
Write-Host "`n步骤3: 显示脚本帮助信息..." -ForegroundColor Green
Write-Host "初始化脚本帮助:" -ForegroundColor Yellow
.\init-directories.ps1 help

Write-Host "`n备份恢复脚本帮助:" -ForegroundColor Yellow
.\backup-restore.ps1 help

Write-Host "`nMySQL运行脚本帮助:" -ForegroundColor Yellow
# 注意: run-mysql.ps1需要Docker运行才能显示完整帮助
Write-Host "(需要Docker Desktop运行才能显示完整信息)"

# 4. 显示常用操作命令
Write-Host "`n步骤4: 常用操作命令示例..." -ForegroundColor Green
Write-Host @"

=== 常用命令速查表 ===

# 环境初始化
.\init-directories.ps1 init     # 初始化所有目录和配置
.\init-directories.ps1 status   # 检查环境状态

# 容器管理（需要Docker运行）
.\run-mysql.ps1 start           # 启动MySQL容器
.\run-mysql.ps1 stop            # 停止MySQL容器  
.\run-mysql.ps1 restart         # 重启MySQL容器
.\run-mysql.ps1 status          # 查看容器状态

# 备份恢复
.\backup-restore.ps1 backup              # 备份所有数据库
.\backup-restore.ps1 backup litemall     # 备份指定数据库
.\backup-restore.ps1 list                # 列出所有备份
.\backup-restore.ps1 cleanup 30          # 清理30天前的备份

=== 配置信息 ===
- 配置文件: .env
- MySQL配置: conf\my.cnf  
- Docker配置: docker-compose.yml
- 备份目录: .\backup\
- 数据目录: .\data\
- 日志目录: .\logs\

=== 连接信息 ===
- 主机: localhost
- 端口: 3306
- 用户名: kkkqkx
- 密码: 1234567kk
- 数据库: litemall
- root密码: root

"@ -ForegroundColor Cyan

Write-Host "`n示例脚本执行完成！" -ForegroundColor Green
Write-Host "请确保Docker Desktop正在运行，然后使用上述命令管理MySQL容器。" -ForegroundColor Yellow