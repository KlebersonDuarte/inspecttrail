IF DB_ID(N'SupportFlow') IS NULL CREATE DATABASE SupportFlow;
GO
IF SUSER_ID(N'supportflow_app') IS NULL CREATE LOGIN supportflow_app WITH PASSWORD = '$(APP_PASSWORD)';
GO
