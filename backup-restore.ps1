# MySQL Docker 备份和恢复脚本 (PowerShell版本)
# 描述: 提供数据库的备份、恢复和管理功能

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

# 检查MySQL容器是否运行
function Test-MySQLRunning {
    $runningContainers = docker ps --format "table {{.Names}}"
    if ($runningContainers -notmatch '^mysql$') {
        Write-Error "MySQL容器未运行"
        return $false
    }
    return $true
}

# 创建备份目录
function New-BackupDirectory {
    $backupDate = Get-Date -Format "yyyyMMdd_HHmmss"
    $backupPath = "./backup/$backupDate"
    New-Item -ItemType Directory -Path $backupPath -Force | Out-Null
    return $backupPath
}

# 备份所有数据库
function Backup-All {
    Write-Info "开始备份所有数据库..."
    
    if (!(Test-MySQLRunning)) {
        exit 1
    }
    
    $backupPath = New-BackupDirectory
    $backupFile = "$backupPath/all-databases.sql"
    
    Write-Info "正在备份到: $backupFile"
    
    $backupResult = docker exec mysql mysqldump -u root -proot --all-databases --single-transaction --quick --lock-tables=false
    if ($LASTEXITCODE -eq 0) {
        $backupResult | Out-File -FilePath $backupFile -Encoding UTF8
        Write-Success "所有数据库备份完成"
        
        # 压缩备份文件
        try {
            Compress-Archive -Path $backupFile -DestinationPath "$backupFile.gz" -Force
            Remove-Item $backupFile
            Write-Success "备份文件已压缩: $backupFile.gz"
            return "$backupFile.gz"
        } catch {
            Write-Warning "压缩备份文件失败"
            return $backupFile
        }
    } else {
        Write-Error "备份失败"
        exit 1
    }
}

# 备份指定数据库
function Backup-Database {
    param([string]$DbName)
    
    if ([string]::IsNullOrEmpty($DbName)) {
        Write-Error "请指定数据库名称"
        exit 1
    }
    
    Write-Info "开始备份数据库: $DbName"
    
    if (!(Test-MySQLRunning)) {
        exit 1
    }
    
    $backupPath = New-BackupDirectory
    $backupFile = "$backupPath/$DbName.sql"
    
    Write-Info "正在备份到: $backupFile"
    
    $backupResult = docker exec mysql mysqldump -u root -proot --single-transaction --quick --lock-tables=false $DbName
    if ($LASTEXITCODE -eq 0) {
        $backupResult | Out-File -FilePath $backupFile -Encoding UTF8
        Write-Success "数据库 $DbName 备份完成"
        
        # 压缩备份文件
        try {
            Compress-Archive -Path $backupFile -DestinationPath "$backupFile.gz" -Force
            Remove-Item $backupFile
            Write-Success "备份文件已压缩: $backupFile.gz"
            return "$backupFile.gz"
        } catch {
            Write-Warning "压缩备份文件失败"
            return $backupFile
        }
    } else {
        Write-Error "数据库 $DbName 备份失败"
        exit 1
    }
}

# 列出所有备份
function Get-Backups {
    Write-Info "列出所有备份文件..."
    
    if (!(Test-Path "./backup")) {
        Write-Warning "备份目录不存在"
        return
    }
    
    Write-Host "备份文件列表:"
    Get-ChildItem -Path "./backup" -Filter "*.sql*" -Recurse -File | Sort-Object LastWriteTime -Descending | ForEach-Object {
        $size = [math]::Round($_.Length / 1KB, 2)
        Write-Host ("  {0,-50} {1,8}KB {2}" -f $_.Name, $size, $_.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss"))
    }
}

# 恢复数据库
function Restore-Database {
    param(
        [string]$BackupFile,
        [string]$TargetDb
    )
    
    if ([string]::IsNullOrEmpty($BackupFile)) {
        Write-Error "请指定备份文件路径"
        exit 1
    }
    
    if (!(Test-Path $BackupFile)) {
        Write-Error "备份文件不存在: $BackupFile"
        exit 1
    }
    
    if (!(Test-MySQLRunning)) {
        exit 1
    }
    
    Write-Warning "警告: 数据库恢复将覆盖现有数据！"
    $response = Read-Host "是否继续? (y/N)"
    if ($response -notmatch '^[Yy]$') {
        Write-Info "恢复操作已取消"
        exit 0
    }
    
    Write-Info "开始恢复数据库..."
    
    # 如果是压缩文件，先解压
    $restoreFile = $BackupFile
    if ($BackupFile -like "*.gz") {
        Write-Info "解压备份文件..."
        $tempFile = "$env:TEMP\restore_$(Get-Random).sql"
        try {
            Expand-Archive -Path $BackupFile -DestinationPath $tempFile -Force
            $restoreFile = $tempFile
        } catch {
            # 如果是gzip格式而不是zip，使用其他方法解压
            Write-Warning "尝试使用gzip解压..."
            $tempFile = "$env:TEMP\restore_$(Get-Random).sql"
            if ($IsLinux -or $IsMacOS) {
                gunzip -c $BackupFile > $tempFile
                $restoreFile = $tempFile
            } else {
                # Windows下使用PowerShell解压gzip
                Add-Type -AssemblyName System.IO.Compression.FileSystem
                $stream = [System.IO.File]::OpenRead($BackupFile)
                $gzipStream = New-Object System.IO.Compression.GzipStream($stream, [System.IO.Compression.CompressionMode]::Decompress)
                $outputStream = [System.IO.File]::Create($tempFile)
                $gzipStream.CopyTo($outputStream)
                $stream.Close()
                $gzipStream.Close()
                $outputStream.Close()
                $restoreFile = $tempFile
            }
        }
    }
    
    # 执行恢复
    try {
        $sqlContent = Get-Content $restoreFile -Raw
        $sqlContent | docker exec -i mysql mysql -u root -proot
        if ($LASTEXITCODE -eq 0) {
            Write-Success "数据库恢复完成"
        } else {
            Write-Error "数据库恢复失败"
            exit 1
        }
    } finally {
        # 清理临时文件
        if ($restoreFile -ne $BackupFile -and (Test-Path $restoreFile)) {
            Remove-Item $restoreFile -Force
        }
    }
}

# 显示数据库信息
function Show-DatabaseInfo {
    Write-Info "数据库信息:"
    
    if (!(Test-MySQLRunning)) {
        exit 1
    }
    
    # 显示数据库列表
    Write-Host "数据库列表:"
    $databases = docker exec mysql mysql -u root -proot -e "SHOW DATABASES;" 2>$null
    if ($LASTEXITCODE -eq 0) {
        $databases -split "`n" | Where-Object { $_ -and $_ -notmatch "Database" -and $_ -notmatch "^-+" } | ForEach-Object {
            Write-Host "  - $_"
        }
    }
    
    # 显示用户信息
    Write-Host ""
    Write-Host "用户列表:"
    $users = docker exec mysql mysql -u root -proot -e "SELECT User, Host FROM mysql.user;" 2>$null
    if ($LASTEXITCODE -eq 0) {
        $users -split "`n" | Where-Object { $_ -and $_ -notmatch "User\s+Host" -and $_ -notmatch "^-+" } | ForEach-Object {
            Write-Host "  $_"
        }
    }
    
    # 显示变量信息
    Write-Host ""
    Write-Host "重要配置:"
    $datadir = docker exec mysql mysql -u root -proot -e "SHOW VARIABLES LIKE 'datadir';" 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "  $datadir"
    }
    $version = docker exec mysql mysql -u root -proot -e "SHOW VARIABLES LIKE 'version';" 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "  $version"
    }
}

# 优化数据库
function Optimize-Database {
    param([string]$DbName)
    
    if ([string]::IsNullOrEmpty($DbName)) {
        Write-Error "请指定数据库名称"
        exit 1
    }
    
    Write-Info "开始优化数据库: $DbName"
    
    if (!(Test-MySQLRunning)) {
        exit 1
    }
    
    # 获取所有表
    $tables = docker exec mysql mysql -u root -proot -e "USE $DbName; SHOW TABLES;" 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Error "无法访问数据库 $DbName"
        exit 1
    }
    
    $tableList = $tables -split "`n" | Where-Object { $_ -and $_ -notmatch "Tables_in_$DbName" -and $_ -notmatch "^-+" }
    
    if ([string]::IsNullOrEmpty($tableList)) {
        Write-Warning "数据库 $DbName 中没有表"
        return
    }
    
    foreach ($table in $tableList) {
        if ($table) {
            Write-Info "优化表: $table"
            $result = docker exec mysql mysql -u root -proot -e "USE $DbName; OPTIMIZE TABLE `$table`;" 2>$null
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "无法优化表: $table"
            }
        }
    }
    
    Write-Success "数据库优化完成"
}

# 清理旧备份
function Clear-OldBackups {
    param([int]$Days = 7)
    
    Write-Info "清理 $Days 天前的备份文件..."
    
    if (!(Test-Path "./backup")) {
        Write-Warning "备份目录不存在"
        return
    }
    
    $cutoffDate = (Get-Date).AddDays(-$Days)
    $oldFiles = Get-ChildItem -Path "./backup" -Filter "*.sql*" -Recurse -File | Where-Object { $_.LastWriteTime -lt $cutoffDate }
    
    if ($oldFiles.Count -eq 0) {
        Write-Info "没有需要清理的旧备份文件"
        return
    }
    
    Write-Info "找到 $($oldFiles.Count) 个旧备份文件，正在清理..."
    $oldFiles | Remove-Item -Force
    
    Write-Success "旧备份清理完成"
}

# 显示使用信息
function Show-Usage {
    Write-Host "MySQL Docker 备份和恢复工具 (PowerShell版本)"
    Write-Host "用法:"
    Write-Host "  .\backup-restore.ps1 [command] [options]"
    Write-Host ""
    Write-Host "命令:"
    Write-Host "  backup [db_name]        - 备份数据库（不指定则备份所有）"
    Write-Host "  restore <file> [db]     - 从备份文件恢复数据库"
    Write-Host "  list                    - 列出所有备份文件"
    Write-Host "  info                    - 显示数据库信息"
    Write-Host "  optimize <db_name>      - 优化数据库"
    Write-Host "  cleanup [days]          - 清理旧备份文件（默认7天）"
    Write-Host ""
    Write-Host "示例:"
    Write-Host "  .\backup-restore.ps1 backup               # 备份所有数据库"
    Write-Host "  .\backup-restore.ps1 backup litemall      # 备份litemall数据库"
    Write-Host "  .\backup-restore.ps1 restore backup.sql   # 恢复备份"
    Write-Host "  .\backup-restore.ps1 list                 # 列出备份"
    Write-Host "  .\backup-restore.ps1 cleanup 30           # 清理30天前的备份"
}

# 主函数
function Invoke-Main {
    param([string]$Command = "")
    
    switch ($Command.ToLower()) {
        "backup" {
            if ($args.Count -eq 0) {
                Backup-All
            } else {
                Backup-Database $args[0]
            }
        }
        "restore" {
            if ($args.Count -eq 0) {
                Write-Error "请指定备份文件"
                exit 1
            }
            Restore-Database $args[0] $args[1]
        }
        "list" {
            Get-Backups
        }
        "info" {
            Show-DatabaseInfo
        }
        "optimize" {
            if ($args.Count -eq 0) {
                Write-Error "请指定数据库名称"
                exit 1
            }
            Optimize-Database $args[0]
        }
        "cleanup" {
            $days = if ($args.Count -gt 0) { [int]$args[0] } else { 7 }
            Clear-OldBackups $days
        }
        default {
            Show-Usage
        }
    }
}

# 执行主函数
Invoke-Main @args