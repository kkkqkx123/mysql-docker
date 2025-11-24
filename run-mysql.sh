#!/bin/bash

# MySQL 8 Docker 改进版运行脚本
# 描述: 使用Docker卷实现数据持久化，防止数据丢失

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 打印信息函数
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_debug() {
    echo -e "${BLUE}[DEBUG]${NC} $1"
}

# 检查Docker是否安装
check_docker() {
    if ! command -v docker &> /dev/null; then
        print_error "Docker未安装，请先安装Docker"
        exit 1
    fi
    
    # 检查Docker是否正在运行
    if ! docker info &> /dev/null; then
        print_error "Docker服务未运行，请启动Docker服务"
        exit 1
    fi
}

# 检查Docker Compose是否安装
check_docker_compose() {
    if ! command -v docker-compose &> /dev/null; then
        print_warning "Docker Compose未安装，将使用传统Docker命令"
        return 1
    fi
    return 0
}

# 创建必要的目录和设置权限
create_directories() {
    print_info "创建必要的目录..."
    
    # 创建配置目录
    mkdir -p ./conf
    mkdir -p ./backup
    mkdir -p ./scripts
    
    # 检查配置文件是否存在，如果不存在则创建
    if [ ! -f "./conf/my.cnf" ]; then
        print_info "创建默认MySQL配置文件..."
        cat > ./conf/my.cnf << 'EOF'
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
EOF
    fi
    
    # 设置目录权限
    chmod -R 755 ./conf
    chmod -R 755 ./backup
    chmod -R 755 ./scripts
}

# 检查数据卷是否存在
check_data_volume() {
    print_info "检查数据卷状态..."
    
    # 检查命名卷是否存在
    if docker volume inspect mysql_data &> /dev/null; then
        local volume_info=$(docker volume inspect mysql_data | grep -o '"Mountpoint": "[^"]*"' | cut -d'"' -f4)
        print_success "数据卷mysql_data已存在: $volume_info"
        return 0
    else
        print_warning "数据卷mysql_data不存在，将创建新数据卷"
        return 1
    fi
}

# 备份现有数据
backup_data() {
    if docker ps --format 'table {{.Names}}' | grep -q '^mysql$'; then
        print_info "备份现有数据库数据..."
        
        local backup_dir="./backup/$(date +%Y%m%d_%H%M%S)"
        mkdir -p "$backup_dir"
        
        # 创建备份
        if docker exec mysql mysqldump -u root -proot --all-databases --single-transaction --quick --lock-tables=false > "$backup_dir/all-databases.sql"; then
            print_success "数据库备份完成: $backup_dir/all-databases.sql"
            
            # 压缩备份文件
            if command -v gzip &> /dev/null; then
                gzip "$backup_dir/all-databases.sql"
                print_success "备份文件已压缩"
            fi
        else
            print_warning "数据库备份失败，继续执行..."
        fi
    fi
}

# 使用Docker Compose启动服务
start_with_compose() {
    print_info "使用Docker Compose启动MySQL服务..."
    
    # 检查docker-compose.yml是否存在
    if [ ! -f "docker-compose.yml" ]; then
        print_error "docker-compose.yml文件不存在"
        return 1
    fi
    
    # 启动服务
    if docker-compose up -d; then
        print_success "MySQL服务启动成功"
        return 0
    else
        print_error "Docker Compose启动失败"
        return 1
    fi
}

# 使用传统Docker命令启动容器
start_with_docker() {
    print_info "使用传统Docker命令启动MySQL容器..."
    
    # 检查容器是否已存在
    if docker ps -a --format 'table {{.Names}}' | grep -q '^mysql$'; then
        print_warning "检测到已存在的MySQL容器"
        
        # 检查容器状态
        if docker ps --format 'table {{.Names}}' | grep -q '^mysql$'; then
            print_warning "MySQL容器正在运行，正在停止..."
            docker stop mysql
        fi
        
        # 备份数据
        backup_data
        
        print_info "启动现有容器..."
        docker start mysql
        return 0
    fi
    
    # 创建数据卷（如果不存在）
    if ! docker volume inspect mysql_data &> /dev/null; then
        print_info "创建数据卷mysql_data..."
        docker volume create mysql_data
    fi
    
    if ! docker volume inspect mysql_logs &> /dev/null; then
        print_info "创建数据卷mysql_logs..."
        docker volume create mysql_logs
    fi
    
    # 运行新容器
    print_info "创建新的MySQL容器..."
    docker run -d \
        --name mysql \
        --restart=always \
        -p 3306:3306 \
        -v mysql_data:/var/lib/mysql \
        -v "$(pwd)/conf:/etc/mysql/conf.d" \
        -v mysql_logs:/var/log/mysql \
        -e MYSQL_ROOT_PASSWORD=root \
        -e MYSQL_USER=kkkqkx \
        -e MYSQL_PASSWORD=1234567kk \
        -e MYSQL_DATABASE=litemall \
        --health-cmd="mysqladmin ping -h localhost -u root -proot" \
        --health-interval=10s \
        --health-timeout=5s \
        --health-retries=5 \
        mysql:8
    
    print_success "MySQL容器创建完成"
}

# 等待MySQL启动完成
wait_for_mysql() {
    print_info "等待MySQL启动完成..."
    
    local max_attempts=30
    local attempt=1
    
    while [ $attempt -le $max_attempts ]; do
        if docker exec mysql mysqladmin ping -h localhost -u root -proot &> /dev/null; then
            print_success "MySQL启动成功！"
            return 0
        fi
        
        print_info "等待MySQL启动... (尝试 $attempt/$max_attempts)"
        sleep 5
        ((attempt++))
    done
    
    print_error "MySQL启动超时"
    return 1
}

# 验证数据完整性
verify_data_integrity() {
    print_info "验证数据完整性..."
    
    # 检查是否可以连接到数据库
    if ! docker exec mysql mysql -u root -proot -e "SELECT 1;" &> /dev/null; then
        print_error "数据库连接失败"
        return 1
    fi
    
    # 检查数据库列表
    local databases=$(docker exec mysql mysql -u root -proot -e "SHOW DATABASES;" | grep -v Database)
    print_info "现有数据库:"
    echo "$databases" | sed 's/^/  - /'
    
    # 检查用户表是否存在（如果litemall数据库存在）
    if echo "$databases" | grep -q "litemall"; then
        print_info "检测到litemall数据库，检查数据表..."
        local tables=$(docker exec mysql mysql -u root -proot -e "USE litemall; SHOW TABLES;" 2>/dev/null | grep -v Tables_in_litemall | head -5)
        if [ -n "$tables" ]; then
            print_success "litemall数据库中包含数据表"
        fi
    fi
    
    return 0
}

# 显示容器状态
show_status() {
    print_info "MySQL容器状态:"
    
    if docker ps -a --format 'table {{.Names}}' | grep -q '^mysql$'; then
        docker ps -a --filter name=mysql --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
        
        # 显示健康状态
        if docker ps --format 'table {{.Names}}' | grep -q '^mysql$'; then
            local health_status=$(docker inspect --format='{{.State.Health.Status}}' mysql 2>/dev/null || echo "unknown")
            print_info "健康状态: $health_status"
        fi
        
        # 显示卷信息
        print_info "数据卷信息:"
        docker volume inspect mysql_data | grep -E '"Name"|"Driver"|"Mountpoint"' | sed 's/^/  /'
        
    else
        print_warning "MySQL容器不存在"
    fi
}

# 停止容器
stop_mysql() {
    print_info "停止MySQL容器..."
    if docker ps --format 'table {{.Names}}' | grep -q '^mysql$'; then
        backup_data
        docker stop mysql
        print_success "MySQL容器已停止"
    else
        print_warning "MySQL容器未运行"
    fi
}

# 重启容器
restart_mysql() {
    print_info "重启MySQL容器..."
    if docker ps -a --format 'table {{.Names}}' | grep -q '^mysql$'; then
        backup_data
        docker restart mysql
        wait_for_mysql
        print_success "MySQL容器已重启"
    else
        print_warning "MySQL容器不存在"
    fi
}

# 清理旧备份
cleanup_old_backups() {
    print_info "清理旧备份文件（保留最近7天）..."
    
    if [ -d "./backup" ]; then
        find ./backup -name "*.sql*" -type f -mtime +7 -delete 2>/dev/null || true
        print_success "旧备份清理完成"
    fi
}

# 显示使用信息
show_usage() {
    echo "MySQL 8 Docker 改进版运行脚本"
    echo "用法:"
    echo "  $0 [start|stop|restart|status|backup|cleanup|compose]"
    echo ""
    echo "命令:"
    echo "  start   - 启动MySQL容器（自动选择最佳方式）"
    echo "  stop    - 停止MySQL容器"
    echo "  restart - 重启MySQL容器"
    echo "  status  - 查看容器和数据卷状态"
    echo "  backup  - 手动备份数据库"
    echo "  cleanup - 清理旧备份文件"
    echo "  compose - 使用Docker Compose启动"
    echo ""
    echo "默认: 不带参数时执行start"
    echo ""
    echo "数据持久化: 使用Docker命名卷mysql_data和mysql_logs"
    echo "备份位置: ./backup/"
    echo "配置文件: ./conf/my.cnf"
}

# 主函数
main() {
    local command=${1:-start}
    
    # 检查Docker环境
    check_docker
    
    # 创建必要的目录
    create_directories
    
    case $command in
        start)
            # 优先尝试使用Docker Compose
            if check_docker_compose && [ -f "docker-compose.yml" ]; then
                if start_with_compose; then
                    wait_for_mysql
                    verify_data_integrity
                else
                    print_warning "Docker Compose启动失败，尝试传统方式..."
                    start_with_docker
                    wait_for_mysql
                    verify_data_integrity
                fi
            else
                start_with_docker
                wait_for_mysql
                verify_data_integrity
            fi
            
            print_success "MySQL容器部署完成！"
            print_info "数据库连接信息："
            print_info "  主机: localhost"
            print_info "  端口: 3306"
            print_info "  用户名: kkkqkx"
            print_info "  密码: 1234567kk"
            print_info "  数据库: litemall"
            print_info "  数据卷: mysql_data (Docker命名卷)"
            print_info "  备份目录: ./backup/"
            ;;
        stop)
            stop_mysql
            ;;
        restart)
            restart_mysql
            ;;
        status)
            show_status
            ;;
        backup)
            backup_data
            ;;
        cleanup)
            cleanup_old_backups
            ;;
        compose)
            if check_docker_compose; then
                start_with_compose
                wait_for_mysql
                verify_data_integrity
            else
                print_error "Docker Compose未安装"
                exit 1
            fi
            ;;
        *)
            show_usage
            ;;
    esac
}

# 执行主函数
main "$@"