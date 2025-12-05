# MySQL 8 Docker 改进版运行脚本 (PowerShell版本)
# 描述: 使用Docker卷实现数据持久化，防止数据丢失

# 设置错误处理
$ErrorActionPreference = "Stop"

# 颜色定义
$Colors = @{
    Red = "Red"
    Green = "Green"
    Yellow = "Yellow"
    Blue = "Blue"
}

# 打印信息函数
function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] " -ForegroundColor $Colors.Green -NoNewline
    Write-Host $Message
}

function Write-Warning {
    param([string]$Message)
    Write-Host "[WARNING] " -ForegroundColor $Colors.Yellow -NoNewline
    Write-Host $Message
}

function Write-Error {
    param([string]$Message)
    Write-Host "[ERROR] " -ForegroundColor $Colors.Red -NoNewline
    Write-Host $Message
}

function Write-Success {
    param([string]$Message)
    Write-Host "[SUCCESS] " -ForegroundColor $Colors.Green -NoNewline
    Write-Host $Message
}

function Write-Debug {
    param([string]$Message)
    Write-Host "[DEBUG] " -ForegroundColor $Colors.Blue -NoNewline
    Write-Host $Message
}

# 检查Docker是否安装
function Test-Docker {
    try {
        $null = docker --version
        Write-Info "Docker已安装"
        
        # 检查Docker是否正在运行
        $dockerInfo = docker info 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Info "Docker服务正在运行"
            return $true
        } else {
            Write-Error "Docker服务未运行，请启动Docker服务"
            return $false
        }
    } catch {
        Write-Error "Docker未安装，请先安装Docker"
        return $false
    }
}

# 检查Docker Compose是否安装
function Test-DockerCompose {
    try {
        $null = docker-compose --version
        Write-Info "Docker Compose已安装"
        return $true
    } catch {
        Write-Warning "Docker Compose未安装，将使用传统Docker命令"
        return $false
    }
}

# 创建必要的目录和设置权限
function New-Directories {
    Write-Info "创建必要的目录..."
    
    # 创建配置目录
    @("conf", "backup", "scripts") | ForEach-Object {
        if (!(Test-Path "./$_")) {
            New-Item -ItemType Directory -Path "./$_" -Force | Out-Null
        }
    }
    
    # 检查配置文件是否存在，如果不存在则创建
    if (!(Test-Path "./conf/my.cnf")) {
        Write-Info "创建默认MySQL配置文件..."
        $mysqlConfig = @"
[mysqld]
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
"@
        $mysqlConfig | Out-File -FilePath "./conf/my.cnf" -Encoding UTF8
    }
    
    # 设置目录权限（Windows下可能不适用）
    if ($IsLinux -or $IsMacOS) {
        chmod -R 755 ./conf
        chmod -R 755 ./backup
        chmod -R 755 ./scripts
    }
}

# 检查数据卷是否存在
function Test-DataVolume {
    Write-Info "检查数据卷状态..."
    
    # 检查命名卷是否存在
    $volumeInfo = docker volume inspect mysql_data 2>$null
    if ($LASTEXITCODE -eq 0) {
        $mountPoint = ($volumeInfo | ConvertFrom-Json).Mountpoint
        Write-Success "数据卷mysql_data已存在: $mountPoint"
        return $true
    } else {
        Write-Warning "数据卷mysql_data不存在，将创建新数据卷"
        return $false
    }
}

# 备份现有数据
function Backup-Data {
    $runningContainers = docker ps --format "table {{.Names}}"
    if ($runningContainers -match '^mysql$') {
        Write-Info "备份现有数据库数据..."
        
        $backupDir = "./backup/$(Get-Date -Format 'yyyyMMdd_HHmmss')"
        New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
        
        # 创建备份
        $backupResult = docker exec mysql mysqldump -u root -proot --all-databases --single-transaction --quick --lock-tables=false
        if ($LASTEXITCODE -eq 0) {
            $backupResult | Out-File -FilePath "$backupDir/all-databases.sql" -Encoding UTF8
            Write-Success "数据库备份完成: $backupDir/all-databases.sql"
            
            # 压缩备份文件
            try {
                Compress-Archive -Path "$backupDir/all-databases.sql" -DestinationPath "$backupDir/all-databases.sql.gz" -Force
                Remove-Item "$backupDir/all-databases.sql"
                Write-Success "备份文件已压缩"
            } catch {
                Write-Warning "压缩备份文件失败"
            }
        } else {
            Write-Warning "数据库备份失败，继续执行..."
        }
    }
}

# 使用Docker Compose启动服务
function Start-WithCompose {
    Write-Info "使用Docker Compose启动MySQL服务..."
    
    # 检查docker-compose.yml是否存在
    if (!(Test-Path "docker-compose.yml")) {
        Write-Error "docker-compose.yml文件不存在"
        return $false
    }
    
    # 启动服务
    docker-compose up -d
    if ($LASTEXITCODE -eq 0) {
        Write-Success "MySQL服务启动成功"
        return $true
    } else {
        Write-Error "Docker Compose启动失败"
        return $false
    }
}

# 使用传统Docker命令启动容器
function Start-WithDocker {
    Write-Info "使用传统Docker命令启动MySQL容器..."
    
    # 检查容器是否已存在
    $allContainers = docker ps -a --format "table {{.Names}}"
    if ($allContainers -match '^mysql$') {
        Write-Warning "检测到已存在的MySQL容器"
        
        # 检查容器状态
        $runningContainers = docker ps --format "table {{.Names}}"
        if ($runningContainers -match '^mysql$') {
            Write-Warning "MySQL容器正在运行，正在停止..."
            docker stop mysql
        }
        
        # 备份数据
        Backup-Data
        
        Write-Info "启动现有容器..."
        docker start mysql
        return
    }
    
    # 创建数据卷（如果不存在）
    $volumeCheck = docker volume inspect mysql_data 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Info "创建数据卷mysql_data..."
        docker volume create mysql_data
    }
    
    $volumeCheck = docker volume inspect mysql_logs 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Info "创建数据卷mysql_logs..."
        docker volume create mysql_logs
    }
    
    # 运行新容器
    Write-Info "创建新的MySQL容器..."
    docker run -d `
        --name mysql `
        --restart=always `
        -p 3306:3306 `
        -v mysql_data:/var/lib/mysql `
        -v "$(Get-Location)/conf:/etc/mysql/conf.d" `
        -v mysql_logs:/var/log/mysql `
        -e MYSQL_ROOT_PASSWORD=root `
        -e MYSQL_USER=kkkqkx `
        -e MYSQL_PASSWORD=1234567kk `
        -e MYSQL_DATABASE=litemall `
        --health-cmd="mysqladmin ping -h localhost -u root -proot" `
        --health-interval=10s `
        --health-timeout=5s `
        --health-retries=5 `
        mysql:8
    
    Write-Success "MySQL容器创建完成"
}

# 等待MySQL启动完成
function Wait-ForMySQL {
    Write-Info "等待MySQL启动完成..."
    
    $maxAttempts = 30
    $attempt = 1
    
    while ($attempt -le $maxAttempts) {
        $pingResult = docker exec mysql mysqladmin ping -h localhost -u root -proot 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Success "MySQL启动成功！"
            return $true
        }
        
        Write-Info "等待MySQL启动... (尝试 $attempt/$maxAttempts)"
        Start-Sleep -Seconds 5
        $attempt++
    }
    
    Write-Error "MySQL启动超时"
    return $false
}

# 验证数据完整性
function Test-DataIntegrity {
    Write-Info "验证数据完整性..."
    
    # 检查是否可以连接到数据库
    $connectionTest = docker exec mysql mysql -u root -proot -e "SELECT 1;" 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Error "数据库连接失败"
        return $false
    }
    
    # 检查数据库列表
    $databases = docker exec mysql mysql -u root -proot -e "SHOW DATABASES;" 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Info "现有数据库:"
        $databases -split "`n" | Where-Object { $_ -and $_ -notmatch "Database" -and $_ -notmatch "^-+" } | ForEach-Object {
            Write-Host "  - $_"
        }
    }
    
    # 检查用户表是否存在（如果litemall数据库存在）
    if ($databases -match "litemall") {
        Write-Info "检测到litemall数据库，检查数据表..."
        $tables = docker exec mysql mysql -u root -proot -e "USE litemall; SHOW TABLES;" 2>$null
        if ($LASTEXITCODE -eq 0 -and $tables) {
            Write-Success "litemall数据库中包含数据表"
        }
    }
    
    return $true
}

# 显示容器状态
function Show-Status {
    Write-Info "MySQL容器状态:"
    
    $allContainers = docker ps -a --format "table {{.Names}}"
    if ($allContainers -match '^mysql$') {
        docker ps -a --filter name=mysql --format "table {{.Names}}	{{.Status}}	{{.Ports}}"
        
        # 显示健康状态
        $runningContainers = docker ps --format "table {{.Names}}"
        if ($runningContainers -match '^mysql$') {
            $healthStatus = docker inspect --format='{{.State.Health.Status}}' mysql 2>$null
            if ($healthStatus) {
                Write-Info "健康状态: $healthStatus"
            }
        }
        
        # 显示卷信息
        Write-Info "数据卷信息:"
        $volumeInfo = docker volume inspect mysql_data | ConvertFrom-Json
        if ($volumeInfo) {
            Write-Host "  Name: $($volumeInfo.Name)"
            Write-Host "  Driver: $($volumeInfo.Driver)"
            Write-Host "  Mountpoint: $($volumeInfo.Mountpoint)"
        }
        
    } else {
        Write-Warning "MySQL容器不存在"
    }
}

# 停止容器
function Stop-MySQL {
    Write-Info "停止MySQL容器..."
    $runningContainers = docker ps --format "table {{.Names}}"
    if ($runningContainers -match '^mysql$') {
        Backup-Data
        docker stop mysql
        Write-Success "MySQL容器已停止"
    } else {
        Write-Warning "MySQL容器未运行"
    }
}

# 重启容器
function Restart-MySQL {
    Write-Info "重启MySQL容器..."
    $allContainers = docker ps -a --format "table {{.Names}}"
    if ($allContainers -match '^mysql$') {
        Backup-Data
        docker restart mysql
        $waitResult = Wait-ForMySQL
        if ($waitResult) {
            Write-Success "MySQL容器已重启"
        } else {
            Write-Error "MySQL容器重启后启动失败"
        }
    } else {
        Write-Warning "MySQL容器不存在"
    }
}

# 清理旧备份
function Clear-OldBackups {
    Write-Info "清理旧备份文件（保留最近7天）..."
    
    if (Test-Path "./backup") {
        $cutoffDate = (Get-Date).AddDays(-7)
        Get-ChildItem -Path "./backup" -File -Recurse | Where-Object { $_.LastWriteTime -lt $cutoffDate } | Remove-Item -Force
        Write-Success "旧备份清理完成"
    }
}

# 显示使用信息
function Show-Usage {
    Write-Host "MySQL 8 Docker 改进版运行脚本 (PowerShell版本)"
    Write-Host "用法:"
    Write-Host "  .\run-mysql.ps1 [start|stop|restart|status|backup|cleanup|compose]"
    Write-Host ""
    Write-Host "命令:"
    Write-Host "  start   - 启动MySQL容器（自动选择最佳方式）"
    Write-Host "  stop    - 停止MySQL容器"
    Write-Host "  restart - 重启MySQL容器"
    Write-Host "  status  - 查看容器和数据卷状态"
    Write-Host "  backup  - 手动备份数据库"
    Write-Host "  cleanup - 清理旧备份文件"
    Write-Host "  compose - 使用Docker Compose启动"
    Write-Host ""
    Write-Host "默认: 不带参数时执行start"
    Write-Host ""
    Write-Host "数据持久化: 使用Docker命名卷mysql_data和mysql_logs"
    Write-Host "备份位置: ./backup/"
    Write-Host "配置文件: ./conf/my.cnf"
}

# 主函数
function Invoke-Main {
    param([string]$Command = "start")
    
    # 检查Docker环境
    $dockerCheck = Test-Docker
    if (!$dockerCheck) {
        exit 1
    }
    
    # 创建必要的目录
    New-Directories
    
    switch ($Command.ToLower()) {
        "start" {
            # 优先尝试使用Docker Compose
            $composeCheck = Test-DockerCompose
            if ($composeCheck -and (Test-Path "docker-compose.yml")) {
                $composeResult = Start-WithCompose
                if ($composeResult) {
                    $waitResult = Wait-ForMySQL
                    if ($waitResult) {
                        Test-DataIntegrity
                    }
                } else {
                    Write-Warning "Docker Compose启动失败，尝试传统方式..."
                    Start-WithDocker
                    $waitResult = Wait-ForMySQL
                    if ($waitResult) {
                        Test-DataIntegrity
                    }
                }
            } else {
                Start-WithDocker
                $waitResult = Wait-ForMySQL
                if ($waitResult) {
                    Test-DataIntegrity
                }
            }
            
            Write-Success "MySQL容器部署完成！"
            Write-Info "数据库连接信息："
            Write-Info "  主机: localhost"
            Write-Info "  端口: 3306"
            Write-Info "  用户名: kkkqkx"
            Write-Info "  密码: 1234567kk"
            Write-Info "  数据库: litemall"
            Write-Info "  数据卷: mysql_data (Docker命名卷)"
            Write-Info "  备份目录: ./backup/"
        }
        "stop" {
            Stop-MySQL
        }
        "restart" {
            Restart-MySQL
        }
        "status" {
            Show-Status
        }
        "backup" {
            Backup-Data
        }
        "cleanup" {
            Clear-OldBackups
        }
        "compose" {
            $composeCheck = Test-DockerCompose
            if ($composeCheck) {
                $composeResult = Start-WithCompose
                if ($composeResult) {
                    $waitResult = Wait-ForMySQL
                    if ($waitResult) {
                        Test-DataIntegrity
                    }
                }
            } else {
                Write-Error "Docker Compose未安装"
                exit 1
            }
        }
        default {
            Show-Usage
        }
    }
}

# 执行主函数
Invoke-Main @args