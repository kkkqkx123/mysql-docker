#!/bin/bash

# MySQL Docker 目录初始化脚本
# 描述: 初始化所有挂载所需的目录，确保权限正确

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

# 检查操作系统类型
check_os() {
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        echo "linux"
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        echo "macos"
    elif [[ "$OSTYPE" == "cygwin" ]] || [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "win32" ]]; then
        echo "windows"
    else
        echo "unknown"
    fi
}

# 创建基础目录结构
create_base_directories() {
    print_info "创建基础目录结构..."
    
    # 配置目录
    mkdir -p ./conf
    print_success "创建配置目录: ./conf"
    
    # 数据目录（用于本地挂载）
    mkdir -p ./data
    print_success "创建数据目录: ./data"
    
    # 日志目录
    mkdir -p ./logs
    print_success "创建日志目录: ./logs"
    
    # 备份目录
    mkdir -p ./backup
    print_success "创建备份目录: ./backup"
    
    # 脚本目录
    mkdir -p ./scripts
    print_success "创建脚本目录: ./scripts"
    
    # 临时目录
    mkdir -p ./tmp
    print_success "创建临时目录: ./tmp"
}

# 设置目录权限
set_directory_permissions() {
    print_info "设置目录权限..."
    
    local os_type=$(check_os)
    
    # 在Linux/macOS上设置权限
    if [[ "$os_type" == "linux" || "$os_type" == "macos" ]]; then
        # 设置目录权限
        chmod 755 ./conf
        chmod 755 ./backup
        chmod 755 ./scripts
        chmod 755 ./tmp
        
        # 数据目录需要MySQL用户可写权限
        chmod 777 ./data
        chmod 777 ./logs
        
        print_success "目录权限设置完成"
    else
        print_warning "Windows系统下权限设置可能受限，请确保目录有适当权限"
    fi
}

# 创建必要的配置文件
create_config_files() {
    print_info "检查并创建必要的配置文件..."
    
    # 检查MySQL配置文件是否存在
    if [ ! -f "./conf/my.cnf" ]; then
        print_info "创建默认MySQL配置文件..."
        cat > ./conf/my.cnf << 'EOF'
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
EOF
        print_success "MySQL配置文件创建完成: ./conf/my.cnf"
    else
        print_info "MySQL配置文件已存在: ./conf/my.cnf"
    fi
    
    # 检查环境变量文件是否存在
    if [ ! -f "./.env" ]; then
        print_info "创建环境变量文件..."
        cat > ./.env << 'EOF'
# MySQL环境变量配置
MYSQL_ROOT_PASSWORD=root
MYSQL_USER=kkkqkx
MYSQL_PASSWORD=1234567kk
MYSQL_DATABASE=litemall
EOF
        print_success "环境变量文件创建完成: ./.env"
    else
        print_info "环境变量文件已存在: ./.env"
    fi
}

# 创建Docker Compose文件
create_docker_compose() {
    print_info "检查并创建Docker Compose文件..."
    
    if [ ! -f "./docker-compose.yml" ]; then
        print_info "创建Docker Compose配置文件..."
        cat > ./docker-compose.yml << 'EOF'
services:
  mysql:
    image: mysql:8
    container_name: mysql
    restart: always
    ports:
      - "3306:3306"
    environment:
      MYSQL_ROOT_PASSWORD: ${MYSQL_ROOT_PASSWORD:-root}
      MYSQL_USER: ${MYSQL_USER:-kkkqkx}
      MYSQL_PASSWORD: ${MYSQL_PASSWORD:-1234567kk}
      MYSQL_DATABASE: ${MYSQL_DATABASE:-litemall}
    volumes:
      - mysql_data:/var/lib/mysql
      - ./conf:/etc/mysql/conf.d
      - mysql_logs:/var/log/mysql
    healthcheck:
      test: ["CMD-SHELL", "mysqladmin ping -h localhost -u root -p${MYSQL_ROOT_PASSWORD:-root}"]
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
EOF
        print_success "Docker Compose文件创建完成: ./docker-compose.yml"
    else
        print_info "Docker Compose文件已存在: ./docker-compose.yml"
    fi
}

# 验证目录结构
validate_directories() {
    print_info "验证目录结构..."
    
    local required_dirs=("./conf" "./data" "./logs" "./backup" "./scripts" "./tmp")
    local required_files=("./conf/my.cnf" "./.env" "./docker-compose.yml")
    
    # 检查目录是否存在
    for dir in "${required_dirs[@]}"; do
        if [ -d "$dir" ]; then
            print_success "目录存在: $dir"
        else
            print_error "目录不存在: $dir"
            return 1
        fi
    done
    
    # 检查文件是否存在
    for file in "${required_files[@]}"; do
        if [ -f "$file" ]; then
            print_success "文件存在: $file"
        else
            print_warning "文件不存在: $file"
        fi
    done
    
    return 0
}

# 显示目录结构
display_directory_structure() {
    print_info "当前目录结构:"
    echo ""
    tree -I '.git|.trae' -a 2>/dev/null || find . -type d -not -path './.git*' -not -path './.trae*' | sed -e 's;[^/]*/;|____;g;s;____|; |;g'
    echo ""
}

# 显示目录权限信息
display_permissions() {
    print_info "目录权限信息:"
    echo ""
    if [[ "$(check_os)" == "linux" || "$(check_os)" == "macos" ]]; then
        ls -la | grep -E '^(d|l)' | head -10
        echo ""
        echo "关键目录权限:"
        for dir in conf data logs backup scripts tmp; do
            if [ -d "./$dir" ]; then
                local perm=$(ls -ld "./$dir" | awk '{print $1}')
                local owner=$(ls -ld "./$dir" | awk '{print $3}')
                local group=$(ls -ld "./$dir" | awk '{print $4}')
                echo "  $dir: $perm (所有者: $owner, 组: $group)"
            fi
        done
    else
        print_warning "Windows系统下权限信息显示可能不完整"
    fi
    echo ""
}

# 显示使用信息
show_usage() {
    echo "MySQL Docker 目录初始化脚本"
    echo "用法:"
    echo "  $0 [init|validate|status|help]"
    echo ""
    echo "命令:"
    echo "  init     - 初始化所有目录和配置文件（默认）"
    echo "  validate - 验证目录结构完整性"
    echo "  status   - 显示当前目录状态和权限"
    echo "  help     - 显示帮助信息"
    echo ""
    echo "功能:"
    echo "  - 创建所有必要的挂载目录"
    echo "  - 设置适当的目录权限"
    echo "  - 创建默认配置文件"
    echo "  - 验证目录结构完整性"
    echo ""
    echo "重要目录:"
    echo "  ./conf/    - MySQL配置文件目录"
    echo "  ./data/    - MySQL数据目录（本地挂载）"
    echo "  ./logs/    - MySQL日志目录"
    echo "  ./backup/  - 数据库备份目录"
    echo "  ./scripts/ - 自定义脚本目录"
    echo "  ./tmp/     - 临时文件目录"
}

# 主函数
main() {
    local command=${1:-init}
    
    case $command in
        init)
            print_info "开始初始化MySQL Docker目录结构..."
            create_base_directories
            set_directory_permissions
            create_config_files
            create_docker_compose
            validate_directories
            display_directory_structure
            display_permissions
            print_success "MySQL Docker目录初始化完成！"
            ;;
        validate)
            print_info "验证目录结构完整性..."
            if validate_directories; then
                print_success "目录结构验证通过！"
            else
                print_error "目录结构验证失败，请运行 '$0 init' 进行初始化"
                exit 1
            fi
            ;;
        status)
            display_directory_structure
            display_permissions
            validate_directories
            ;;
        help|--help|-h)
            show_usage
            ;;
        *)
            print_error "未知命令: $command"
            show_usage
            exit 1
            ;;
    esac
}

# 执行主函数
main "$@"