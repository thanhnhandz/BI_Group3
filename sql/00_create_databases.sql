/* =====================================================================
   00 – TẠO CSDL VÀ TÀI KHOẢN ETL
   Chạy 1 lần trong SSMS bằng tài khoản Windows (quyền sysadmin).
   Đổi mật khẩu bên dưới, rồi ghi cùng mật khẩu đó vào file .env (SQL_PASSWORD).
   Mật khẩu: ≥ 8 ký tự, có chữ hoa, chữ thường, số, ký tự đặc biệt.
   ===================================================================== */

-- 1. Hai CSDL theo kiến trúc Single DDS (doc mục 4.2, 4.3)
IF DB_ID('Supermarket_Stage') IS NULL CREATE DATABASE Supermarket_Stage;
IF DB_ID('Supermarket_DDS')   IS NULL CREATE DATABASE Supermarket_DDS;
GO

-- 2. Login SQL cho Mage.ai (chạy trong Docker, không dùng được Windows login) và dbt
IF SUSER_ID('etl_user') IS NULL
    CREATE LOGIN etl_user WITH PASSWORD = 'DoiMatKhauO_Day#2026', CHECK_POLICY = ON;
GO

-- 3. Quyền db_owner trên từng CSDL (dbt cần tạo / xóa bảng, schema)
USE Supermarket_Stage;
IF USER_ID('etl_user') IS NULL CREATE USER etl_user FOR LOGIN etl_user;
ALTER ROLE db_owner ADD MEMBER etl_user;
GO

USE Supermarket_DDS;
IF USER_ID('etl_user') IS NULL CREATE USER etl_user FOR LOGIN etl_user;
ALTER ROLE db_owner ADD MEMBER etl_user;
GO

-- 4. Kiểm tra
SELECT name FROM sys.databases WHERE name LIKE 'Supermarket%';
SELECT name, type_desc FROM sys.server_principals WHERE name = 'etl_user';
