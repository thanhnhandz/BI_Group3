CREATE DATABASE Supermarket_Stage;
CREATE DATABASE Supermarket_DDS;
GO

-- 2. Tạo login SQL cho Mage.ai và dbt 
CREATE LOGIN etl_user WITH PASSWORD = '123456789Qa!', CHECK_POLICY = ON;
GO

-- 3. Cấp quyền cho etl_user trên cả 2 CSDL
USE Supermarket_Stage;
CREATE USER etl_user FOR LOGIN etl_user;
ALTER ROLE db_owner ADD MEMBER etl_user;
GO

USE Supermarket_DDS;
CREATE USER etl_user FOR LOGIN etl_user;
ALTER ROLE db_owner ADD MEMBER etl_user;
GO

-- 4. Kiểm tra
SELECT name FROM sys.databases WHERE name LIKE 'Supermarket%';
SELECT name, type_desc FROM sys.server_principals WHERE name = 'etl_user';