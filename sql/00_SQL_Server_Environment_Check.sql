SELECT
    @@SERVERNAME AS ServerName,
    @@VERSION AS SQLServerVersion,
    SERVERPROPERTY('Edition') AS Edition,
    DB_NAME() AS CurrentDatabase;


