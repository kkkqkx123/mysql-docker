# 修复MySQL配置文件权限的脚本
# 问题：my.cnf文件在Docker容器内具有全局可写权限，导致MySQL忽略该配置

Write-Host "正在修复MySQL配置文件权限..." -ForegroundColor Green

# 停止MySQL容器
Write-Host "停止MySQL容器..." -ForegroundColor Yellow
docker-compose down

# 检查并修复conf目录权限
Write-Host "检查conf目录权限..." -ForegroundColor Yellow
if (Test-Path .\conf\my.cnf) {
    # 在Windows上，我们需要通过Docker容器来设置正确的权限
    Write-Host "创建临时容器来修复文件权限..." -ForegroundColor Yellow
    
    # 创建一个临时容器来修改文件权限
    docker run --rm -v ${PWD}\conf:/conf -w /conf alpine chmod 644 my.cnf
    
    Write-Host "文件权限修复完成！" -ForegroundColor Green
} else {
    Write-Host "未找到my.cnf文件，请检查配置" -ForegroundColor Red
}

# 重新启动MySQL容器
Write-Host "重新启动MySQL容器..." -ForegroundColor Green
docker-compose up -d

Write-Host "等待MySQL启动完成..." -ForegroundColor Yellow
Start-Sleep -Seconds 10

# 检查MySQL状态
Write-Host "检查MySQL状态..." -ForegroundColor Yellow
docker-compose logs mysql --tail=20

Write-Host "修复完成！现在my.cnf配置文件应该不会被忽略了。" -ForegroundColor Green