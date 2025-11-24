-- 创建测试数据库
CREATE DATABASE IF NOT EXISTS test_persistence;
USE test_persistence;

-- 创建测试表
CREATE TABLE IF NOT EXISTS test_table (
    id INT PRIMARY KEY,
    name VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 插入测试数据
INSERT INTO test_table (id, name) VALUES (1, '测试数据 - 持久化验证');
INSERT INTO test_table (id, name) VALUES (2, 'Docker卷测试数据');

-- 查询数据
SELECT * FROM test_table;

-- 显示数据库列表
SHOW DATABASES;