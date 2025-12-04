-- SQL placeholder
-- You can add your database initialization SQL commands here
IF OBJECT_ID('dbo.Fournisseurs', 'U') IS NOT NULL DROP TABLE dbo.Fournisseurs;
GO

CREATE TABLE dbo.Fournisseurs (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Nom NVARCHAR(200) NOT NULL,
    Adresse NVARCHAR(500) NULL,
    Telephone NVARCHAR(50) NULL,
    Email NVARCHAR(200) NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

IF OBJECT_ID('dbo.Articles', 'U') IS NOT NULL DROP TABLE dbo.Articles;
GO

CREATE TABLE dbo.Articles (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Nom NVARCHAR(200) NOT NULL,
    Description NVARCHAR(1000) NULL,
    PrixUnitaire DECIMAL(18,2) NOT NULL DEFAULT 0.00,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

IF OBJECT_ID('dbo.Approvisionnements', 'U') IS NOT NULL DROP TABLE dbo.Approvisionnements;
GO

CREATE TABLE dbo.Approvisionnements (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Reference NVARCHAR(50) NOT NULL UNIQUE,
    DateApprov DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    FournisseurId INT NOT NULL,
    Observations NVARCHAR(MAX) NULL,
    MontantTotal DECIMAL(18,2) NOT NULL DEFAULT 0.00,
    Statut NVARCHAR(50) NOT NULL DEFAULT 'En attente',
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_Approvisionnements_Fournisseurs FOREIGN KEY (FournisseurId)
        REFERENCES dbo.Fournisseurs(Id) ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

CREATE INDEX IX_Approvisionnements_DateApprov ON dbo.Approvisionnements(DateApprov);
CREATE INDEX IX_Approvisionnements_FournisseurId ON dbo.Approvisionnements(FournisseurId);
GO

IF OBJECT_ID('dbo.LigneAppros', 'U') IS NOT NULL DROP TABLE dbo.LigneAppros;
GO

CREATE TABLE dbo.LigneAppros (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    ApprovisionnementId INT NOT NULL,
    ArticleId INT NOT NULL,
    Quantite INT NOT NULL CHECK (Quantite >= 0),
    PrixUnitaire DECIMAL(18,2) NOT NULL DEFAULT 0.00,
    Montant AS (Quantite * PrixUnitaire) PERSISTED,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_LigneAppros_Approvisionnements FOREIGN KEY (ApprovisionnementId)
        REFERENCES dbo.Approvisionnements(Id) ON DELETE CASCADE ON UPDATE NO ACTION,
    CONSTRAINT FK_LigneAppros_Articles FOREIGN KEY (ArticleId)
        REFERENCES dbo.Articles(Id) ON DELETE NO ACTION ON UPDATE NO ACTION
);
GO

CREATE INDEX IX_LigneAppros_ApprovisionnementId ON dbo.LigneAppros(ApprovisionnementId);
CREATE INDEX IX_LigneAppros_ArticleId ON dbo.LigneAppros(ArticleId);
GO

IF OBJECT_ID('dbo.ApproRefSeq', 'SO') IS NOT NULL DROP SEQUENCE dbo.ApproRefSeq;
GO

CREATE SEQUENCE dbo.ApproRefSeq
    AS INT
    START WITH 1
    INCREMENT BY 1;
GO

IF OBJECT_ID('dbo.ufn_GenerateReference', 'FN') IS NOT NULL DROP FUNCTION dbo.ufn_GenerateReference;
GO

CREATE FUNCTION dbo.ufn_GenerateReference()
RETURNS NVARCHAR(50)
AS
BEGIN
    DECLARE @num INT = NEXT VALUE FOR dbo.ApproRefSeq;
    DECLARE @year NVARCHAR(4) = CONVERT(NVARCHAR(4), DATEPART(YEAR, SYSUTCDATETIME()));
    RETURN CONCAT('APP-', @year, '-', RIGHT(CONCAT('000', @num), 3));
END;
GO

IF TYPE_ID('dbo.LigneType') IS NULL
BEGIN
    CREATE TYPE dbo.LigneType AS TABLE
    (
        ArticleId INT NOT NULL,
        Quantite INT NOT NULL,
        PrixUnitaire DECIMAL(18,2) NOT NULL
    );
END;
GO

IF OBJECT_ID('dbo.sp_InsertApprovisionnement', 'P') IS NOT NULL DROP PROCEDURE dbo.sp_InsertApprovisionnement;
GO

CREATE PROCEDURE dbo.sp_InsertApprovisionnement
    @FournisseurId INT,
    @DateApprov DATETIME2 = NULL,
    @Observations NVARCHAR(MAX) = NULL,
    @Statut NVARCHAR(50) = 'En attente',
    @Lignes dbo.LigneType READONLY
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Reference NVARCHAR(50) = dbo.ufn_GenerateReference();

        INSERT INTO dbo.Approvisionnements (Reference, DateApprov, FournisseurId, Observations, Statut)
        VALUES (@Reference, ISNULL(@DateApprov, SYSUTCDATETIME()), @FournisseurId, @Observations, @Statut);

        DECLARE @ApproId INT = SCOPE_IDENTITY();

        INSERT INTO dbo.LigneAppros (ApprovisionnementId, ArticleId, Quantite, PrixUnitaire)
        SELECT @ApproId, ArticleId, Quantite, PrixUnitaire FROM @Lignes;

        UPDATE a
        SET MontantTotal = ISNULL((
            SELECT SUM(l.Montant) FROM dbo.LigneAppros l WHERE l.ApprovisionnementId = a.Id
        ), 0)
        FROM dbo.Approvisionnements a
        WHERE a.Id = @ApproId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
        DECLARE @ErrNo INT = ERROR_NUMBER();
        RAISERROR('Proc failed. Error %d: %s', 16, 1, @ErrNo, @ErrMsg);
    END CATCH
END;
GO

INSERT INTO dbo.Fournisseurs (Nom, Adresse, Telephone, Email)
VALUES
    (N'Textiles Dakar SARL', N'Rue A, Dakar', N'+221770000001', N'contact@textilesdakar.sn'),
    (N'Mercerie Centrale', N'Rue B, Dakar', N'+221770000002', N'info@mercerie.sn');
GO

INSERT INTO dbo.Articles (Nom, Description, PrixUnitaire)
VALUES
    (N'Tissu coton', N'Tissu 100% coton', 1500.00),
    (N'Boutons pack', N'Pack 100 boutons', 200.00),
    (N'Aiguille', N'Aiguille couture', 50.00);
GO

DECLARE @lignesSample dbo.LigneType;
INSERT INTO @lignesSample (ArticleId, Quantite, PrixUnitaire) VALUES (1, 10, 1500.00);
INSERT INTO @lignesSample (ArticleId, Quantite, PrixUnitaire) VALUES (2, 5, 200.00);
INSERT INTO @lignesSample (ArticleId, Quantite, PrixUnitaire) VALUES (3, 20, 50.00);

EXEC dbo.sp_InsertApprovisionnement @FournisseurId = 1, @Observations = N'Livraison initiale', @Lignes = @lignesSample;
GO

CREATE OR ALTER VIEW dbo.vw_StatsApprovisionnements
AS
SELECT
    COUNT(*) AS NombreApprovisionnements,
    SUM(MontantTotal) AS TotalMontants,
    (SELECT TOP 1 f.Nom
     FROM dbo.Fournisseurs f
     JOIN dbo.Approvisionnements a ON a.FournisseurId = f.Id
     GROUP BY f.Nom
     ORDER BY SUM(a.MontantTotal) DESC) AS FournisseurPrincipal
FROM dbo.Approvisionnements;
GO

CREATE OR ALTER VIEW dbo.vw_ApproSummary
AS
SELECT
    a.Id,
    a.Reference,
    a.DateApprov,
    a.FournisseurId,
    f.Nom AS FournisseurNom,
    a.MontantTotal,
    a.Statut,
    ISNULL((SELECT COUNT(1) FROM dbo.LigneAppros l WHERE l.ApprovisionnementId = a.Id), 0) AS ArticlesCount
FROM dbo.Approvisionnements a
LEFT JOIN dbo.Fournisseurs f ON f.Id = a.FournisseurId;
GO
IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
        DECLARE @ErrNo INT = ERROR_NUMBER();
        RAISERROR('Proc failed. Error %d: %s', 16, 1, @ErrNo, @ErrMsg);
    END CATCH
END;