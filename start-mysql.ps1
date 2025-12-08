# MySQL Docker启动脚本 - 自动修复权限问题
# 解决"World-writable config file"警告

param(
    [switch]$FixPermissions = $true
)

Write-Host "=== MySQL Docker启动脚本 ===" -ForegroundColor Cyan

# 检查Docker是否运行
try {
    docker version > $null 2>&1
} catch {
    Write-Host "错误: Docker未运行或未安装" -ForegroundColor Red
    exit 1
}

# 停止现有容器
Write-Host "停止现有MySQL容器..." -ForegroundColor Yellow
docker-compose down

if ($FixPermissions) {
    # 修复配置文件权限
    Write-Host "检查并修复配置文件权限..." -ForegroundColor Yellow
    
    if (Test-Path .\conf\my.cnf) {
        # 使用Alpine容器修复权限
        docker run --rm -v ${PWD}\conf:/conf -w /conf alpine chmod 644 my.cnf
        Write-Host "✓ 配置文件权限修复完成" -ForegroundColor Green
    } else {
        Write-Host "⚠ 未找到my.cnf文件" -ForegroundColor Yellow
    }
}

# 启动MySQL容器
Write-Host "启动MySQL容器..." -ForegroundColor Green
docker-compose up -d

# 等待MySQL启动
Write-Host "等待MySQL启动完成..." -ForegroundColor Yellow
Start-Sleep -Seconds 15

# 检查启动状态
Write-Host "检查MySQL启动状态..." -ForegroundColor Cyan
$logs = docker-compose logs mysql --tail=10

# 检查是否有权限警告
if ($logs -match "World-writable config file") {
    Write-Host "⚠ 仍然存在权限警告，可能需要重新修复权限" -ForegroundColor Yellow
} else {
    Write-Host "✓ MySQL启动成功，无权限警告" -ForegroundColor Green
}

# 显示最后几条日志
Write-Host "`n最后10条日志:" -ForegroundColor Cyan
$logs

Write-Host "`n=== 启动完成 ===" -ForegroundColor Cyan
Write-Host "MySQL容器已启动，端口: 3306" -ForegroundColor Green
Write-Host "Root密码: root" -ForegroundColor Green
Write-Host "数据库: litemall" -ForegroundColor Green