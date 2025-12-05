# MySQL Docker 目录初始化脚本 (PowerShell版本)
# 描述: 初始化所有挂载所需的目录，确保权限正确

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

# 检查操作系统类型
function Get-OS {
    if ($PSVersionTable.Platform -eq "Unix") {
        if ($IsMacOS) {
            return "macos"
        } else {
            return "linux"
        }
    } elseif ($PSVersionTable.Platform -eq "Win32NT" -or $env:OS -like "Windows*") {
        return "windows"
    } else {
        return "unknown"
    }
}

# 创建基础目录结构
function New-BaseDirectories {
    Write-Info "创建基础目录结构..."
    
    # 配置目录
    if (!(Test-Path "./conf")) {
        New-Item -ItemType Directory -Path "./conf" -Force | Out-Null
        Write-Success "创建配置目录: ./conf"
    }
    
    # 数据目录（用于本地挂载）
    if (!(Test-Path "./data")) {
        New-Item -ItemType Directory -Path "./data" -Force | Out-Null
        Write-Success "创建数据目录: ./data"
    }
    
    # 日志目录
    if (!(Test-Path "./logs")) {
        New-Item -ItemType Directory -Path "./logs" -Force | Out-Null
        Write-Success "创建日志目录: ./logs"
    }
    
    # 备份目录
    if (!(Test-Path "./backup")) {
        New-Item -ItemType Directory -Path "./backup" -Force | Out-Null
        Write-Success "创建备份目录: ./backup"
    }
    
    # 脚本目录
    if (!(Test-Path "./scripts")) {
        New-Item -ItemType Directory -Path "./scripts" -Force | Out-Null
        Write-Success "创建脚本目录: ./scripts"
    }
    
    # 临时目录
    if (!(Test-Path "./tmp")) {
        New-Item -ItemType Directory -Path "./tmp" -Force | Out-Null
        Write-Success "创建临时目录: ./tmp"
    }
}

# 设置目录权限
function Set-DirectoryPermissions {
    Write-Info "设置目录权限..."
    
    $osType = Get-OS
    
    if ($osType -eq "linux" -or $osType -eq "macos") {
        # 设置目录权限
        chmod 755 ./conf
        chmod 755 ./backup
        chmod 755 ./scripts
        chmod 755 ./tmp
        
        # 数据目录需要MySQL用户可写权限
        chmod 777 ./data
        chmod 777 ./logs
        
        Write-Success "目录权限设置完成"
    } else {
        Write-Warning "Windows系统下权限设置可能受限，请确保目录有适当权限"
    }
}

# 创建必要的配置文件
function New-ConfigFiles {
    Write-Info "检查并创建必要的配置文件..."
    
    # 检查MySQL配置文件是否存在
    if (!(Test-Path "./conf/my.cnf")) {
        Write-Info "创建默认MySQL配置文件..."
        $mysqlConfig = @"
[mysqld]
# 基础配置
port = 3306
socket = /var/run/mysqld/mysqld.sock
pid-file = /var/run/mysqld/mysqld.pid

# 字符集配置
character-set-server = utf8mb4
collation-server = utf8mb4_unicode_ci

# 连接配置
max_connections = 1000
max_connect_errors = 1000000
wait_timeout = 1814400
interactive_timeout = 1814400
max_allowed_packet = 100M

# 时区配置
default-time-zone = '+8:00'

# 日志配置
log_error = /var/log/mysql/error.log
slow_query_log = 1
slow_query_log_file = /var/log/mysql/slow.log
long_query_time = 2
log_queries_not_using_indexes = 1

# 存储引擎配置
default-storage-engine = InnoDB

# InnoDB配置
innodb_buffer_pool_size = 1G
innodb_log_file_size = 256M
innodb_flush_log_at_trx_commit = 1
innodb_lock_wait_timeout = 50
innodb_file_per_table = 1

# 安全配置
skip-name-resolve
secure-file-priv = /var/lib/mysql-files

# 性能优化
query_cache_type = 0
query_cache_size = 0
table_open_cache = 2000
thread_cache_size = 100

# 容器化优化
skip-host-cache
skip-external-locking

[client]
default-character-set = utf8mb4

[mysql]
default-character-set = utf8mb4
"@
        $mysqlConfig | Out-File -FilePath "./conf/my.cnf" -Encoding UTF8
        Write-Success "MySQL配置文件创建完成: ./conf/my.cnf"
    } else {
        Write-Info "MySQL配置文件已存在: ./conf/my.cnf"
    }
    
    # 检查环境变量文件是否存在
    if (!(Test-Path "./.env")) {
        Write-Info "创建环境变量文件..."
        $envConfig = @"
# MySQL环境变量配置
MYSQL_ROOT_PASSWORD=root
MYSQL_USER=kkkqkx
MYSQL_PASSWORD=1234567kk
MYSQL_DATABASE=litemall
"@
        $envConfig | Out-File -FilePath "./.env" -Encoding UTF8
        Write-Success "环境变量文件创建完成: ./.env"
    } else {
        Write-Info "环境变量文件已存在: ./.env"
    }
}

# 创建Docker Compose文件
function New-DockerCompose {
    Write-Info "检查并创建Docker Compose文件..."
    
    if (!(Test-Path "./docker-compose.yml")) {
        Write-Info "创建Docker Compose配置文件..."
        $dockerCompose = @"
services:
  mysql:
    image: mysql:8
    container_name: mysql
    restart: always
    ports:
      - "3306:3306"
    environment:
      MYSQL_ROOT_PASSWORD: `${MYSQL_ROOT_PASSWORD:-root}
      MYSQL_USER: `${MYSQL_USER:-kkkqkx}
      MYSQL_PASSWORD: `${MYSQL_PASSWORD:-1234567kk}
      MYSQL_DATABASE: `${MYSQL_DATABASE:-litemall}
    volumes:
      - mysql_data:/var/lib/mysql
      - ./conf:/etc/mysql/conf.d
      - mysql_logs:/var/log/mysql
    healthcheck:
      test: ["CMD-SHELL", "mysqladmin ping -h localhost -u root -p`${MYSQL_ROOT_PASSWORD:-root}"]
      interval: 10s
      timeout: 5s
      retries: 5
      start_period: 30s
    networks:
      - mysql_network

volumes:
  mysql_data:
    driver: local
  mysql_logs:
    driver: local

networks:
  mysql_network:
    driver: bridge
"@
        $dockerCompose | Out-File -FilePath "./docker-compose.yml" -Encoding UTF8
        Write-Success "Docker Compose文件创建完成: ./docker-compose.yml"
    } else {
        Write-Info "Docker Compose文件已存在: ./docker-compose.yml"
    }
}

# 验证目录结构
function Test-Directories {
    Write-Info "验证目录结构..."
    
    $requiredDirs = @("./conf", "./data", "./logs", "./backup", "./scripts", "./tmp")
    $requiredFiles = @("./conf/my.cnf", "./.env", "./docker-compose.yml")
    
    # 检查目录是否存在
    foreach ($dir in $requiredDirs) {
        if (Test-Path $dir) {
            Write-Success "目录存在: $dir"
        } else {
            Write-Error "目录不存在: $dir"
            return $false
        }
    }
    
    # 检查文件是否存在
    foreach ($file in $requiredFiles) {
        if (Test-Path $file) {
            Write-Success "文件存在: $file"
        } else {
            Write-Warning "文件不存在: $file"
        }
    }
    
    return $true
}

# 显示目录结构
function Show-DirectoryStructure {
    Write-Info "当前目录结构:"
    Write-Host ""
    
    # 使用PowerShell的Get-ChildItem来显示目录结构
    Get-ChildItem -Directory | Where-Object { $_.Name -notmatch '^\.(git|trae)' } | ForEach-Object {
        Write-Host "├── $($_.Name)/"
        Get-ChildItem -Path $_.FullName -File | ForEach-Object {
            Write-Host "│   ├── $($_.Name)"
        }
    }
    
    Get-ChildItem -File | Where-Object { $_.Name -notmatch '^\.' } | ForEach-Object {
        Write-Host "├── $($_.Name)"
    }
    Write-Host ""
}

# 显示目录权限信息
function Show-Permissions {
    Write-Info "目录权限信息:"
    Write-Host ""
    
    $osType = Get-OS
    if ($osType -eq "linux" -or $osType -eq "macos") {
        Write-Host "关键目录权限:"
        @("conf", "data", "logs", "backup", "scripts", "tmp") | ForEach-Object {
            $dirPath = "./$_"
            if (Test-Path $dirPath) {
                $acl = Get-Acl $dirPath
                $owner = $acl.Owner
                Write-Host "  $_`: $($acl.AccessToString) (所有者: $owner)"
            }
        }
    } else {
        Write-Warning "Windows系统下权限信息显示可能不完整"
        Write-Host "目录列表:"
        Get-ChildItem -Directory | Format-Table Name, @{Name="Mode";Expression={$_.Mode}}, @{Name="LastWriteTime";Expression={$_.LastWriteTime}}
    }
    Write-Host ""
}

# 显示使用信息
function Show-Usage {
    Write-Host "MySQL Docker 目录初始化脚本 (PowerShell版本)"
    Write-Host "用法:"
    Write-Host "  .\init-directories.ps1 [init|validate|status|help]"
    Write-Host ""
    Write-Host "命令:"
    Write-Host "  init     - 初始化所有目录和配置文件（默认）"
    Write-Host "  validate - 验证目录结构完整性"
    Write-Host "  status   - 显示当前目录状态和权限"
    Write-Host "  help     - 显示帮助信息"
    Write-Host ""
    Write-Host "功能:"
    Write-Host "  - 创建所有必要的挂载目录"
    Write-Host "  - 设置适当的目录权限"
    Write-Host "  - 创建默认配置文件"
    Write-Host "  - 验证目录结构完整性"
    Write-Host ""
    Write-Host "重要目录:"
    Write-Host "  ./conf/    - MySQL配置文件目录"
    Write-Host "  ./data/    - MySQL数据目录（本地挂载）"
    Write-Host "  ./logs/    - MySQL日志目录"
    Write-Host "  ./backup/  - 数据库备份目录"
    Write-Host "  ./scripts/ - 自定义脚本目录"
    Write-Host "  ./tmp/     - 临时文件目录"
}

# 主函数
function Invoke-Main {
    param([string]$Command = "init")
    
    switch ($Command.ToLower()) {
        "init" {
            Write-Info "开始初始化MySQL Docker目录结构..."
            New-BaseDirectories
            Set-DirectoryPermissions
            New-ConfigFiles
            New-DockerCompose
            $validationResult = Test-Directories
            Show-DirectoryStructure
            Show-Permissions
            if ($validationResult) {
                Write-Success "MySQL Docker目录初始化完成！"
            } else {
                Write-Error "初始化过程中发现一些问题"
            }
        }
        "validate" {
            Write-Info "验证目录结构完整性..."
            $validationResult = Test-Directories
            if ($validationResult) {
                Write-Success "目录结构验证通过！"
            } else {
                Write-Error "目录结构验证失败，请运行 'init' 进行初始化"
                exit 1
            }
        }
        "status" {
            Show-DirectoryStructure
            Show-Permissions
            Test-Directories
        }
        "help" {
            Show-Usage
        }
        default {
            Write-Error "未知命令: $Command"
            Show-Usage
            exit 1
        }
    }
}

# 执行主函数
Invoke-Main @args