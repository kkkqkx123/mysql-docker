#!/bin/bash

# MySQL Docker 备份和恢复脚本
# 描述: 提供数据库的备份、恢复和管理功能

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

# 检查MySQL容器是否运行
check_mysql_running() {
    if ! docker ps --format 'table {{.Names}}' | grep -q '^mysql$'; then
        print_error "MySQL容器未运行"
        return 1
    fi
    return 0
}

# 创建备份目录
create_backup_dir() {
    local backup_date=$(date +%Y%m%d_%H%M%S)
    local backup_path="./backup/$backup_date"
    mkdir -p "$backup_path"
    echo "$backup_path"
}

# 备份所有数据库
backup_all() {
    print_info "开始备份所有数据库..."
    
    if ! check_mysql_running; then
        exit 1
    fi
    
    local backup_path=$(create_backup_dir)
    local backup_file="$backup_path/all-databases.sql"
    
    print_info "正在备份到: $backup_file"
    
    if docker exec mysql mysqldump -u root -proot --all-databases --single-transaction --quick --lock-tables=false > "$backup_file"; then
        print_success "所有数据库备份完成"
        
        # 压缩备份文件
        if command -v gzip &> /dev/null; then
            gzip "$backup_file"
            print_success "备份文件已压缩: ${backup_file}.gz"
            echo "${backup_file}.gz"
        else
            echo "$backup_file"
        fi
    else
        print_error "备份失败"
        exit 1
    fi
}

# 备份指定数据库
backup_database() {
    local db_name=$1
    
    if [ -z "$db_name" ]; then
        print_error "请指定数据库名称"
        exit 1
    fi
    
    print_info "开始备份数据库: $db_name"
    
    if ! check_mysql_running; then
        exit 1
    fi
    
    local backup_path=$(create_backup_dir)
    local backup_file="$backup_path/${db_name}.sql"
    
    print_info "正在备份到: $backup_file"
    
    if docker exec mysql mysqldump -u root -proot --single-transaction --quick --lock-tables=false "$db_name" > "$backup_file"; then
        print_success "数据库 $db_name 备份完成"
        
        # 压缩备份文件
        if command -v gzip &> /dev/null; then
            gzip "$backup_file"
            print_success "备份文件已压缩: ${backup_file}.gz"
            echo "${backup_file}.gz"
        else
            echo "$backup_file"
        fi
    else
        print_error "数据库 $db_name 备份失败"
        exit 1
    fi
}

# 列出所有备份
list_backups() {
    print_info "列出所有备份文件..."
    
    if [ ! -d "./backup" ]; then
        print_warning "备份目录不存在"
        return 0
    fi
    
    echo "备份文件列表:"
    find ./backup -name "*.sql*" -type f | sort -r | while read -r file; do
        local size=$(du -h "$file" | cut -f1)
        local date=$(stat -c %y "$file" 2>/dev/null || stat -f %Sm "$file" 2>/dev/null || echo "unknown")
        printf "  %-50s %8s %s\n" "$(basename "$file")" "$size" "$date"
    done
}

# 恢复数据库
restore_database() {
    local backup_file=$1
    local target_db=${2:-}
    
    if [ -z "$backup_file" ]; then
        print_error "请指定备份文件路径"
        exit 1
    fi
    
    if [ ! -f "$backup_file" ]; then
        print_error "备份文件不存在: $backup_file"
        exit 1
    fi
    
    if ! check_mysql_running; then
        exit 1
    fi
    
    print_warning "警告: 数据库恢复将覆盖现有数据！"
    read -p "是否继续? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_info "恢复操作已取消"
        exit 0
    fi
    
    print_info "开始恢复数据库..."
    
    # 如果是压缩文件，先解压
    local restore_file="$backup_file"
    if [[ "$backup_file" == *.gz ]]; then
        print_info "解压备份文件..."
        gunzip -c "$backup_file" > "/tmp/restore_$$.sql"
        restore_file="/tmp/restore_$$.sql"
    fi
    
    # 执行恢复
    if docker exec -i mysql mysql -u root -proot < "$restore_file"; then
        print_success "数据库恢复完成"
    else
        print_error "数据库恢复失败"
        exit 1
    fi
    
    # 清理临时文件
    if [[ "$backup_file" == *.gz ]] && [ -f "/tmp/restore_$$.sql" ]; then
        rm -f "/tmp/restore_$$.sql"
    fi
}

# 显示数据库信息
show_database_info() {
    print_info "数据库信息:"
    
    if ! check_mysql_running; then
        exit 1
    fi
    
    # 显示数据库列表
    echo "数据库列表:"
    docker exec mysql mysql -u root -proot -e "SHOW DATABASES;" | grep -v Database | sed 's/^/  - /'
    
    # 显示用户信息
    echo
    echo "用户列表:"
    docker exec mysql mysql -u root -proot -e "SELECT User, Host FROM mysql.user;" | grep -v "User\|Host" | sed 's/^/  /'
    
    # 显示变量信息
    echo
    echo "重要配置:"
    docker exec mysql mysql -u root -proot -e "SHOW VARIABLES LIKE 'datadir';" | grep -v "Variable_name\|Value" | sed 's/^/  /'
    docker exec mysql mysql -u root -proot -e "SHOW VARIABLES LIKE 'version';" | grep -v "Variable_name\|Value" | sed 's/^/  /'
}

# 优化数据库
optimize_database() {
    local db_name=$1
    
    if [ -z "$db_name" ]; then
        print_error "请指定数据库名称"
        exit 1
    fi
    
    print_info "开始优化数据库: $db_name"
    
    if ! check_mysql_running; then
        exit 1
    fi
    
    # 获取所有表
    local tables=$(docker exec mysql mysql -u root -proot -e "USE $db_name; SHOW TABLES;" | grep -v "Tables_in_$db_name")
    
    if [ -z "$tables" ]; then
        print_warning "数据库 $db_name 中没有表"
        return 0
    fi
    
    echo "$tables" | while read -r table; do
        if [ -n "$table" ]; then
            print_info "优化表: $table"
            docker exec mysql mysql -u root -proot -e "USE $db_name; OPTIMIZE TABLE \`$table\`;" 2>/dev/null || print_warning "无法优化表: $table"
        fi
    done
    
    print_success "数据库优化完成"
}

# 清理旧备份
cleanup_old_backups() {
    local days=${1:-7}
    
    print_info "清理 $days 天前的备份文件..."
    
    if [ ! -d "./backup" ]; then
        print_warning "备份目录不存在"
        return 0
    fi
    
    local count=$(find ./backup -name "*.sql*" -type f -mtime +$days | wc -l)
    
    if [ $count -eq 0 ]; then
        print_info "没有需要清理的旧备份文件"
        return 0
    fi
    
    print_info "找到 $count 个旧备份文件，正在清理..."
    find ./backup -name "*.sql*" -type f -mtime +$days -delete
    
    print_success "旧备份清理完成"
}

# 显示使用信息
show_usage() {
    echo "MySQL Docker 备份和恢复工具"
    echo "用法:"
    echo "  $0 [command] [options]"
    echo ""
    echo "命令:"
    echo "  backup [db_name]        - 备份数据库（不指定则备份所有）"
    echo "  restore <file> [db]     - 从备份文件恢复数据库"
    echo "  list                    - 列出所有备份文件"
    echo "  info                    - 显示数据库信息"
    echo "  optimize <db_name>      - 优化数据库"
    echo "  cleanup [days]          - 清理旧备份文件（默认7天）"
    echo ""
    echo "示例:"
    echo "  $0 backup               # 备份所有数据库"
    echo "  $0 backup litemall      # 备份litemall数据库"
    echo "  $0 restore backup.sql   # 恢复备份"
    echo "  $0 list                 # 列出备份"
    echo "  $0 cleanup 30         # 清理30天前的备份"
}

# 主函数
main() {
    local command=$1
    shift || true
    
    case $command in
        backup)
            if [ $# -eq 0 ]; then
                backup_all
            else
                backup_database "$1"
            fi
            ;;
        restore)
            if [ $# -eq 0 ]; then
                print_error "请指定备份文件"
                exit 1
            fi
            restore_database "$1" "$2"
            ;;
        list)
            list_backups
            ;;
        info)
            show_database_info
            ;;
        optimize)
            if [ $# -eq 0 ]; then
                print_error "请指定数据库名称"
                exit 1
            fi
            optimize_database "$1"
            ;;
        cleanup)
            cleanup_old_backups "${1:-7}"
            ;;
        *)
            show_usage
            ;;
    esac
}

# 执行主函数
main "$@"