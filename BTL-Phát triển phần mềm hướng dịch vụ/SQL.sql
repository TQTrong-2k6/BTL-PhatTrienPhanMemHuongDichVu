USE master;
GO

IF DB_ID(N'LogisticsManagement') IS NOT NULL
BEGIN
    ALTER DATABASE LogisticsManagement SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE LogisticsManagement;
END;
GO

CREATE DATABASE LogisticsManagement;
GO

USE LogisticsManagement;
GO

/* =========================================================
   1. AUTHENTICATION & RBAC
   ========================================================= */

CREATE TABLE dbo.Users (
    UserID          BIGINT IDENTITY(1,1) PRIMARY KEY,
    FullName        NVARCHAR(150) NOT NULL,
    Email           VARCHAR(255) NOT NULL,
    Phone           VARCHAR(20) NULL,
    PasswordHash    NVARCHAR(500) NOT NULL,
    UserStatus      VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    EmailVerifiedAt DATETIME2 NULL,
    CreatedAt       DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    UpdatedAt       DATETIME2 NULL,
    DeletedAt       DATETIME2 NULL,
    CONSTRAINT UQ_Users_Email UNIQUE (Email),
    CONSTRAINT CK_Users_Status CHECK (UserStatus IN ('ACTIVE','INACTIVE','LOCKED'))
);
GO

CREATE UNIQUE INDEX UX_Users_Phone
ON dbo.Users(Phone)
WHERE Phone IS NOT NULL;
GO

CREATE TABLE dbo.Roles (
    RoleID      INT IDENTITY(1,1) PRIMARY KEY,
    RoleCode    VARCHAR(50) NOT NULL UNIQUE,
    RoleName    NVARCHAR(100) NOT NULL,
    Description NVARCHAR(255) NULL
);
GO

CREATE TABLE dbo.Permissions (
    PermissionID INT IDENTITY(1,1) PRIMARY KEY,
    PermissionCode VARCHAR(100) NOT NULL UNIQUE,
    Description NVARCHAR(255) NULL
);
GO

CREATE TABLE dbo.UserRoles (
    UserID BIGINT NOT NULL,
    RoleID INT NOT NULL,
    AssignedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_UserRoles PRIMARY KEY (UserID, RoleID),
    CONSTRAINT FK_UserRoles_Users FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID),
    CONSTRAINT FK_UserRoles_Roles FOREIGN KEY (RoleID) REFERENCES dbo.Roles(RoleID)
);
GO

CREATE TABLE dbo.RolePermissions (
    RoleID INT NOT NULL,
    PermissionID INT NOT NULL,
    CONSTRAINT PK_RolePermissions PRIMARY KEY (RoleID, PermissionID),
    CONSTRAINT FK_RolePermissions_Roles FOREIGN KEY (RoleID) REFERENCES dbo.Roles(RoleID),
    CONSTRAINT FK_RolePermissions_Permissions FOREIGN KEY (PermissionID) REFERENCES dbo.Permissions(PermissionID)
);
GO

CREATE TABLE dbo.RefreshTokens (
    RefreshTokenID BIGINT IDENTITY(1,1) PRIMARY KEY,
    UserID BIGINT NOT NULL,
    TokenHash NVARCHAR(500) NOT NULL,
    ExpiresAt DATETIME2 NOT NULL,
    RevokedAt DATETIME2 NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT FK_RefreshTokens_Users FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID)
);
GO

CREATE TABLE dbo.PasswordResetTokens (
    PasswordResetTokenID BIGINT IDENTITY(1,1) PRIMARY KEY,
    UserID BIGINT NOT NULL,
    TokenHash NVARCHAR(500) NOT NULL,
    ExpiresAt DATETIME2 NOT NULL,
    UsedAt DATETIME2 NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT FK_PasswordResetTokens_Users FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID)
);
GO

/* =========================================================
   2. MASTER DATA & SHIPMENTS
   ========================================================= */

CREATE TABLE dbo.Addresses (
    AddressID BIGINT IDENTITY(1,1) PRIMARY KEY,
    ContactName NVARCHAR(150) NOT NULL,
    ContactPhone VARCHAR(20) NOT NULL,
    Province NVARCHAR(100) NOT NULL,
    District NVARCHAR(100) NOT NULL,
    Ward NVARCHAR(100) NOT NULL,
    StreetAddress NVARCHAR(255) NOT NULL,
    Latitude DECIMAL(10,7) NULL,
    Longitude DECIMAL(10,7) NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME()
);
GO

CREATE TABLE dbo.PackageTypes (
    PackageTypeID INT IDENTITY(1,1) PRIMARY KEY,
    TypeName NVARCHAR(100) NOT NULL UNIQUE,
    Description NVARCHAR(255) NULL,
    IsActive BIT NOT NULL DEFAULT 1,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME()
);
GO

CREATE TABLE dbo.Vehicles (
    VehicleID BIGINT IDENTITY(1,1) PRIMARY KEY,
    PlateNumber VARCHAR(20) NOT NULL UNIQUE,
    VehicleType NVARCHAR(80) NOT NULL,
    Brand NVARCHAR(100) NULL,
    MaxWeight DECIMAL(10,2) NOT NULL,
    VehicleStatus VARCHAR(20) NOT NULL DEFAULT 'AVAILABLE',
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT CK_Vehicles_MaxWeight CHECK (MaxWeight > 0),
    CONSTRAINT CK_Vehicles_Status CHECK (VehicleStatus IN ('AVAILABLE','IN_USE','MAINTENANCE','INACTIVE'))
);
GO

CREATE TABLE dbo.Drivers (
    DriverID BIGINT IDENTITY(1,1) PRIMARY KEY,
    UserID BIGINT NOT NULL UNIQUE,
    VehicleID BIGINT NULL,
    LicenseNumber VARCHAR(50) NOT NULL UNIQUE,
    DriverStatus VARCHAR(20) NOT NULL DEFAULT 'AVAILABLE',
    HiredAt DATE NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    DeletedAt DATETIME2 NULL,
    CONSTRAINT FK_Drivers_Users FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID),
    CONSTRAINT FK_Drivers_Vehicles FOREIGN KEY (VehicleID) REFERENCES dbo.Vehicles(VehicleID),
    CONSTRAINT CK_Drivers_Status CHECK (DriverStatus IN ('AVAILABLE','ON_DUTY','INACTIVE'))
);
GO

CREATE TABLE dbo.Shipments (
    ShipmentID BIGINT IDENTITY(1,1) PRIMARY KEY,
    TrackingCode VARCHAR(30) NOT NULL UNIQUE,
    SenderID BIGINT NOT NULL,
    PickupAddressID BIGINT NOT NULL,
    DeliveryAddressID BIGINT NOT NULL,
    ReceiverName NVARCHAR(150) NOT NULL,
    ReceiverPhone VARCHAR(20) NOT NULL,
    PackageTypeID INT NOT NULL,
    Weight DECIMAL(10,2) NOT NULL,
    CODAmount DECIMAL(18,2) NOT NULL DEFAULT 0,
    ShippingFee DECIMAL(18,2) NOT NULL DEFAULT 0,
    CODFee DECIMAL(18,2) NOT NULL DEFAULT 0,
    ShipmentStatus VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    Note NVARCHAR(1000) NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    UpdatedAt DATETIME2 NULL,
    DeletedAt DATETIME2 NULL,
    RowVersion ROWVERSION,
    CONSTRAINT FK_Shipments_Sender FOREIGN KEY (SenderID) REFERENCES dbo.Users(UserID),
    CONSTRAINT FK_Shipments_PickupAddress FOREIGN KEY (PickupAddressID) REFERENCES dbo.Addresses(AddressID),
    CONSTRAINT FK_Shipments_DeliveryAddress FOREIGN KEY (DeliveryAddressID) REFERENCES dbo.Addresses(AddressID),
    CONSTRAINT FK_Shipments_PackageTypes FOREIGN KEY (PackageTypeID) REFERENCES dbo.PackageTypes(PackageTypeID),
    CONSTRAINT CK_Shipments_Weight CHECK (Weight > 0),
    CONSTRAINT CK_Shipments_Amounts CHECK (CODAmount >= 0 AND ShippingFee >= 0 AND CODFee >= 0),
    CONSTRAINT CK_Shipments_Status CHECK (ShipmentStatus IN
        ('PENDING','CONFIRMED','ASSIGNED','PICKED','IN_TRANSIT',
         'OUT_FOR_DELIVERY','DELIVERY_FAILED','DELIVERED','RETURNED','CANCELLED'))
);
GO

CREATE TABLE dbo.Waybills (
    WaybillID BIGINT IDENTITY(1,1) PRIMARY KEY,
    ShipmentID BIGINT NOT NULL UNIQUE,
    WaybillCode VARCHAR(40) NOT NULL UNIQUE,
    IssuedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    IssuedBy BIGINT NOT NULL,
    PDFUrl NVARCHAR(500) NULL,
    CONSTRAINT FK_Waybills_Shipments FOREIGN KEY (ShipmentID) REFERENCES dbo.Shipments(ShipmentID),
    CONSTRAINT FK_Waybills_Users FOREIGN KEY (IssuedBy) REFERENCES dbo.Users(UserID)
);
GO

CREATE TABLE dbo.ShipmentItems (
    ShipmentItemID BIGINT IDENTITY(1,1) PRIMARY KEY,
    ShipmentID BIGINT NOT NULL,
    ItemName NVARCHAR(200) NOT NULL,
    Quantity INT NOT NULL,
    Weight DECIMAL(10,2) NULL,
    DeclaredValue DECIMAL(18,2) NULL,
    Note NVARCHAR(500) NULL,
    CONSTRAINT FK_ShipmentItems_Shipments FOREIGN KEY (ShipmentID) REFERENCES dbo.Shipments(ShipmentID),
    CONSTRAINT CK_ShipmentItems_Quantity CHECK (Quantity > 0),
    CONSTRAINT CK_ShipmentItems_Weight CHECK (Weight IS NULL OR Weight > 0),
    CONSTRAINT CK_ShipmentItems_Value CHECK (DeclaredValue IS NULL OR DeclaredValue >= 0)
);
GO

CREATE TABLE dbo.Payments (
    PaymentID BIGINT IDENTITY(1,1) PRIMARY KEY,
    ShipmentID BIGINT NOT NULL,
    Amount DECIMAL(18,2) NOT NULL,
    PaymentMethod VARCHAR(30) NOT NULL,
    PaymentStatus VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    PaidAt DATETIME2 NULL,
    TransactionReference VARCHAR(100) NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT FK_Payments_Shipments FOREIGN KEY (ShipmentID) REFERENCES dbo.Shipments(ShipmentID),
    CONSTRAINT CK_Payments_Amount CHECK (Amount >= 0),
    CONSTRAINT CK_Payments_Method CHECK (PaymentMethod IN ('CASH','BANK_TRANSFER','E_WALLET','CARD')),
    CONSTRAINT CK_Payments_Status CHECK (PaymentStatus IN ('PENDING','PAID','FAILED','REFUNDED'))
);
GO

CREATE UNIQUE INDEX UX_Payments_TransactionReference
ON dbo.Payments(TransactionReference)
WHERE TransactionReference IS NOT NULL;
GO

/* =========================================================
   3. ROUTES & DRIVER ASSIGNMENTS
   ========================================================= */

CREATE TABLE dbo.Routes (
    RouteID BIGINT IDENTITY(1,1) PRIMARY KEY,
    RouteCode VARCHAR(30) NOT NULL UNIQUE,
    RouteName NVARCHAR(150) NOT NULL,
    StartAddressID BIGINT NULL,
    EndAddressID BIGINT NULL,
    PlannedStartAt DATETIME2 NULL,
    ActualStartAt DATETIME2 NULL,
    CompletedAt DATETIME2 NULL,
    RouteStatus VARCHAR(20) NOT NULL DEFAULT 'PLANNED',
    CreatedBy BIGINT NOT NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT FK_Routes_StartAddress FOREIGN KEY (StartAddressID) REFERENCES dbo.Addresses(AddressID),
    CONSTRAINT FK_Routes_EndAddress FOREIGN KEY (EndAddressID) REFERENCES dbo.Addresses(AddressID),
    CONSTRAINT FK_Routes_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES dbo.Users(UserID),
    CONSTRAINT CK_Routes_Status CHECK (RouteStatus IN ('PLANNED','ASSIGNED','IN_PROGRESS','COMPLETED','CANCELLED'))
);
GO

CREATE TABLE dbo.RouteShipments (
    RouteShipmentID BIGINT IDENTITY(1,1) PRIMARY KEY,
    RouteID BIGINT NOT NULL,
    ShipmentID BIGINT NOT NULL,
    AddedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    ShipmentRouteStatus VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    CONSTRAINT FK_RouteShipments_Routes FOREIGN KEY (RouteID) REFERENCES dbo.Routes(RouteID),
    CONSTRAINT FK_RouteShipments_Shipments FOREIGN KEY (ShipmentID) REFERENCES dbo.Shipments(ShipmentID),
    CONSTRAINT UQ_RouteShipments UNIQUE (RouteID, ShipmentID),
    CONSTRAINT CK_RouteShipments_Status CHECK (ShipmentRouteStatus IN ('PENDING','PICKED','COMPLETED','SKIPPED'))
);
GO

CREATE TABLE dbo.RouteStops (
    RouteStopID BIGINT IDENTITY(1,1) PRIMARY KEY,
    RouteID BIGINT NOT NULL,
    RouteShipmentID BIGINT NULL,
    AddressID BIGINT NOT NULL,
    StopOrder INT NOT NULL,
    StopType VARCHAR(20) NOT NULL,
    StopStatus VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    PlannedArrival DATETIME2 NULL,
    ActualArrival DATETIME2 NULL,
    Note NVARCHAR(500) NULL,
    CONSTRAINT FK_RouteStops_Routes FOREIGN KEY (RouteID) REFERENCES dbo.Routes(RouteID),
    CONSTRAINT FK_RouteStops_RouteShipments FOREIGN KEY (RouteShipmentID) REFERENCES dbo.RouteShipments(RouteShipmentID),
    CONSTRAINT FK_RouteStops_Addresses FOREIGN KEY (AddressID) REFERENCES dbo.Addresses(AddressID),
    CONSTRAINT UQ_RouteStops_Order UNIQUE (RouteID, StopOrder),
    CONSTRAINT CK_RouteStops_Order CHECK (StopOrder > 0),
    CONSTRAINT CK_RouteStops_Type CHECK (StopType IN ('WAREHOUSE','PICKUP','DELIVERY','TRANSFER')),
    CONSTRAINT CK_RouteStops_Status CHECK (StopStatus IN ('PENDING','ARRIVED','COMPLETED','SKIPPED'))
);
GO

CREATE TABLE dbo.DriverAssignments (
    DriverAssignmentID BIGINT IDENTITY(1,1) PRIMARY KEY,
    RouteID BIGINT NOT NULL,
    DriverID BIGINT NOT NULL,
    AssignedBy BIGINT NOT NULL,
    AssignedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    StartedAt DATETIME2 NULL,
    EndedAt DATETIME2 NULL,
    AssignmentStatus VARCHAR(20) NOT NULL DEFAULT 'ASSIGNED',
    CONSTRAINT FK_DriverAssignments_Routes FOREIGN KEY (RouteID) REFERENCES dbo.Routes(RouteID),
    CONSTRAINT FK_DriverAssignments_Drivers FOREIGN KEY (DriverID) REFERENCES dbo.Drivers(DriverID),
    CONSTRAINT FK_DriverAssignments_AssignedBy FOREIGN KEY (AssignedBy) REFERENCES dbo.Users(UserID),
    CONSTRAINT CK_DriverAssignments_Status CHECK (AssignmentStatus IN ('ASSIGNED','IN_PROGRESS','COMPLETED','CANCELLED'))
);
GO

CREATE UNIQUE INDEX UX_DriverAssignments_OneActiveDriverPerRoute
ON dbo.DriverAssignments(RouteID)
WHERE AssignmentStatus IN ('ASSIGNED','IN_PROGRESS');
GO

/* =========================================================
   4. TRACKING & DELIVERY PROOF
   ========================================================= */

CREATE TABLE dbo.StatusEvents (
    StatusEventID BIGINT IDENTITY(1,1) PRIMARY KEY,
    ShipmentID BIGINT NOT NULL,
    OldStatus VARCHAR(30) NULL,
    NewStatus VARCHAR(30) NOT NULL,
    ChangedBy BIGINT NULL,
    RouteStopID BIGINT NULL,
    Note NVARCHAR(1000) NULL,
    Latitude DECIMAL(10,7) NULL,
    Longitude DECIMAL(10,7) NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT FK_StatusEvents_Shipments FOREIGN KEY (ShipmentID) REFERENCES dbo.Shipments(ShipmentID),
    CONSTRAINT FK_StatusEvents_Users FOREIGN KEY (ChangedBy) REFERENCES dbo.Users(UserID),
    CONSTRAINT FK_StatusEvents_RouteStops FOREIGN KEY (RouteStopID) REFERENCES dbo.RouteStops(RouteStopID)
);
GO

CREATE TABLE dbo.DeliveryProofs (
    DeliveryProofID BIGINT IDENTITY(1,1) PRIMARY KEY,
    ShipmentID BIGINT NOT NULL,
    DriverID BIGINT NOT NULL,
    ProofType VARCHAR(20) NOT NULL,
    FileUrl NVARCHAR(500) NOT NULL,
    ReceiverName NVARCHAR(150) NULL,
    ReceiverNote NVARCHAR(500) NULL,
    Latitude DECIMAL(10,7) NULL,
    Longitude DECIMAL(10,7) NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT FK_DeliveryProofs_Shipments FOREIGN KEY (ShipmentID) REFERENCES dbo.Shipments(ShipmentID),
    CONSTRAINT FK_DeliveryProofs_Drivers FOREIGN KEY (DriverID) REFERENCES dbo.Drivers(DriverID),
    CONSTRAINT CK_DeliveryProofs_Type CHECK (ProofType IN ('PHOTO','SIGNATURE'))
);
GO

/* =========================================================
   5. COD & RECONCILIATION
   ========================================================= */

CREATE TABLE dbo.CODTransactions (
    CODTransactionID BIGINT IDENTITY(1,1) PRIMARY KEY,
    ShipmentID BIGINT NOT NULL,
    DriverID BIGINT NOT NULL,
    TransactionType VARCHAR(20) NOT NULL,
    Amount DECIMAL(18,2) NOT NULL,
    TransactionStatus VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    ReferenceCode VARCHAR(50) NOT NULL UNIQUE,
    Note NVARCHAR(500) NULL,
    RecordedBy BIGINT NOT NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT FK_CODTransactions_Shipments FOREIGN KEY (ShipmentID) REFERENCES dbo.Shipments(ShipmentID),
    CONSTRAINT FK_CODTransactions_Drivers FOREIGN KEY (DriverID) REFERENCES dbo.Drivers(DriverID),
    CONSTRAINT FK_CODTransactions_Users FOREIGN KEY (RecordedBy) REFERENCES dbo.Users(UserID),
    CONSTRAINT CK_CODTransactions_Type CHECK (TransactionType IN ('COLLECT','REMIT','ADJUSTMENT','REFUND')),
    CONSTRAINT CK_CODTransactions_Status CHECK (TransactionStatus IN ('PENDING','CONFIRMED','REJECTED','CANCELLED')),
    CONSTRAINT CK_CODTransactions_Amount CHECK (Amount > 0)
);
GO

CREATE TABLE dbo.CODReconciliations (
    CODReconciliationID BIGINT IDENTITY(1,1) PRIMARY KEY,
    ReconciliationCode VARCHAR(50) NOT NULL UNIQUE,
    ReconciledBy BIGINT NOT NULL,
    TotalExpected DECIMAL(18,2) NOT NULL DEFAULT 0,
    TotalActual DECIMAL(18,2) NOT NULL DEFAULT 0,
    DifferenceAmount DECIMAL(18,2) NOT NULL DEFAULT 0,
    ReconciliationStatus VARCHAR(20) NOT NULL DEFAULT 'DRAFT',
    Note NVARCHAR(1000) NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    ConfirmedAt DATETIME2 NULL,
    CONSTRAINT FK_CODReconciliations_Users FOREIGN KEY (ReconciledBy) REFERENCES dbo.Users(UserID),
    CONSTRAINT CK_CODReconciliations_Status CHECK (ReconciliationStatus IN ('DRAFT','CONFIRMED','CANCELLED'))
);
GO

CREATE TABLE dbo.CODReconciliationItems (
    CODReconciliationItemID BIGINT IDENTITY(1,1) PRIMARY KEY,
    CODReconciliationID BIGINT NOT NULL,
    CODTransactionID BIGINT NOT NULL UNIQUE,
    ExpectedAmount DECIMAL(18,2) NOT NULL,
    ActualAmount DECIMAL(18,2) NOT NULL,
    DifferenceAmount AS (ActualAmount - ExpectedAmount) PERSISTED,
    Note NVARCHAR(500) NULL,
    CONSTRAINT FK_CODReconciliationItems_Reconciliations FOREIGN KEY (CODReconciliationID) REFERENCES dbo.CODReconciliations(CODReconciliationID),
    CONSTRAINT FK_CODReconciliationItems_Transactions FOREIGN KEY (CODTransactionID) REFERENCES dbo.CODTransactions(CODTransactionID),
    CONSTRAINT CK_CODReconciliationItems_Amounts CHECK (ExpectedAmount >= 0 AND ActualAmount >= 0)
);
GO

/* =========================================================
   6. SYSTEM MANAGEMENT
   ========================================================= */

CREATE TABLE dbo.AuditLogs (
    AuditLogID BIGINT IDENTITY(1,1) PRIMARY KEY,
    UserID BIGINT NULL,
    ActionName VARCHAR(100) NOT NULL,
    EntityType VARCHAR(100) NOT NULL,
    EntityID BIGINT NULL,
    OldValues NVARCHAR(MAX) NULL,
    NewValues NVARCHAR(MAX) NULL,
    IPAddress VARCHAR(45) NULL,
    UserAgent NVARCHAR(500) NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT FK_AuditLogs_Users FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID)
);
GO

CREATE TABLE dbo.Notifications (
    NotificationID BIGINT IDENTITY(1,1) PRIMARY KEY,
    UserID BIGINT NOT NULL,
    Title NVARCHAR(200) NOT NULL,
    Message NVARCHAR(1000) NOT NULL,
    NotificationType VARCHAR(50) NOT NULL,
    ReferenceType VARCHAR(50) NULL,
    ReferenceID BIGINT NULL,
    IsRead BIT NOT NULL DEFAULT 0,
    ReadAt DATETIME2 NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT FK_Notifications_Users FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID)
);
GO

CREATE TABLE dbo.IdempotencyKeys (
    IdempotencyKeyID BIGINT IDENTITY(1,1) PRIMARY KEY,
    IdempotencyKey VARCHAR(150) NOT NULL,
    UserID BIGINT NOT NULL,
    RequestHash VARCHAR(128) NOT NULL,
    ResponseStatus INT NULL,
    ResponseBody NVARCHAR(MAX) NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    ExpiresAt DATETIME2 NOT NULL,
    CONSTRAINT UQ_IdempotencyKeys_User_Key UNIQUE (UserID, IdempotencyKey),
    CONSTRAINT FK_IdempotencyKeys_Users FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID)
);
GO

/* =========================================================
   7. INDEXES FOR COMMON SEARCHES
   ========================================================= */

CREATE INDEX IX_Shipments_Status_CreatedAt
ON dbo.Shipments(ShipmentStatus, CreatedAt DESC);
GO

CREATE INDEX IX_Shipments_Sender_CreatedAt
ON dbo.Shipments(SenderID, CreatedAt DESC);
GO

CREATE INDEX IX_StatusEvents_Shipment_CreatedAt
ON dbo.StatusEvents(ShipmentID, CreatedAt DESC);
GO

CREATE INDEX IX_RouteShipments_Shipment
ON dbo.RouteShipments(ShipmentID);
GO

CREATE INDEX IX_DriverAssignments_Driver_Status
ON dbo.DriverAssignments(DriverID, AssignmentStatus);
GO

CREATE INDEX IX_CODTransactions_Driver_CreatedAt
ON dbo.CODTransactions(DriverID, CreatedAt DESC);
GO

CREATE INDEX IX_Notifications_User_Read_CreatedAt
ON dbo.Notifications(UserID, IsRead, CreatedAt DESC);
GO

/* =========================================================
   8. SEED DATA
   ========================================================= */

INSERT INTO dbo.Roles(RoleCode, RoleName, Description)
VALUES
('ADMIN', N'Quản trị viên', N'Toàn quyền quản lý hệ thống'),
('DISPATCHER', N'Điều phối viên', N'Quản lý đơn hàng, tuyến đường và phân công tài xế'),
('DRIVER', N'Tài xế', N'Nhận tuyến, cập nhật trạng thái và xác nhận giao hàng'),
('CUSTOMER', N'Khách hàng', N'Tạo đơn và theo dõi đơn vận chuyển'),
('ACCOUNTANT', N'Kế toán', N'Quản lý COD và đối soát');
GO

INSERT INTO dbo.Permissions(PermissionCode, Description)
VALUES
('user.manage', N'Quản lý người dùng'),
('role.manage', N'Quản lý vai trò và quyền'),
('shipment.create', N'Tạo đơn vận chuyển'),
('shipment.view', N'Xem đơn vận chuyển'),
('shipment.update', N'Cập nhật đơn vận chuyển'),
('shipment.cancel', N'Hủy đơn vận chuyển'),
('shipment.assign', N'Gán đơn vào tuyến'),
('route.create', N'Tạo tuyến đường'),
('route.update', N'Cập nhật tuyến đường'),
('route.view', N'Xem tuyến đường'),
('driver.manage', N'Quản lý tài xế'),
('cod.collect', N'Ghi nhận thu COD'),
('cod.reconcile', N'Đối soát COD'),
('report.view', N'Xem báo cáo'),
('report.export', N'Xuất báo cáo');
GO

-- Dữ liệu tài khoản demo. PasswordHash cần thay bằng hash thật từ backend.
INSERT INTO dbo.Users(FullName, Email, Phone, PasswordHash, UserStatus, EmailVerifiedAt)
VALUES
(N'Quản trị hệ thống', 'admin@logistics.local', '0900000001', 'REPLACE_WITH_BCRYPT_HASH', 'ACTIVE', SYSDATETIME()),
(N'Điều phối viên 01', 'dispatcher@logistics.local', '0900000002', 'REPLACE_WITH_BCRYPT_HASH', 'ACTIVE', SYSDATETIME()),
(N'Tài xế Nguyễn Văn An', 'driver1@logistics.local', '0900000003', 'REPLACE_WITH_BCRYPT_HASH', 'ACTIVE', SYSDATETIME()),
(N'Khách hàng Trần Minh', 'customer1@logistics.local', '0900000004', 'REPLACE_WITH_BCRYPT_HASH', 'ACTIVE', SYSDATETIME()),
(N'Kế toán 01', 'accountant@logistics.local', '0900000005', 'REPLACE_WITH_BCRYPT_HASH', 'ACTIVE', SYSDATETIME());
GO

INSERT INTO dbo.UserRoles(UserID, RoleID)
SELECT u.UserID, r.RoleID
FROM (VALUES
    ('admin@logistics.local', 'ADMIN'),
    ('dispatcher@logistics.local', 'DISPATCHER'),
    ('driver1@logistics.local', 'DRIVER'),
    ('customer1@logistics.local', 'CUSTOMER'),
    ('accountant@logistics.local', 'ACCOUNTANT')
) v(Email, RoleCode)
JOIN dbo.Users u ON u.Email = v.Email
JOIN dbo.Roles r ON r.RoleCode = v.RoleCode;
GO

-- Gán quyền mẫu theo vai trò.
INSERT INTO dbo.RolePermissions(RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM dbo.Roles r
CROSS JOIN dbo.Permissions p
WHERE r.RoleCode = 'ADMIN';
GO

INSERT INTO dbo.RolePermissions(RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM dbo.Roles r
JOIN dbo.Permissions p ON p.PermissionCode IN
('shipment.create','shipment.view','shipment.update','shipment.cancel',
 'shipment.assign','route.create','route.update','route.view','driver.manage','report.view')
WHERE r.RoleCode = 'DISPATCHER';
GO

INSERT INTO dbo.RolePermissions(RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM dbo.Roles r
JOIN dbo.Permissions p ON p.PermissionCode IN
('shipment.view','route.view','cod.collect')
WHERE r.RoleCode = 'DRIVER';
GO

INSERT INTO dbo.RolePermissions(RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM dbo.Roles r
JOIN dbo.Permissions p ON p.PermissionCode IN
('shipment.create','shipment.view')
WHERE r.RoleCode = 'CUSTOMER';
GO

INSERT INTO dbo.RolePermissions(RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM dbo.Roles r
JOIN dbo.Permissions p ON p.PermissionCode IN
('shipment.view','cod.reconcile','report.view','report.export')
WHERE r.RoleCode = 'ACCOUNTANT';
GO

INSERT INTO dbo.PackageTypes(TypeName, Description)
VALUES
(N'Hàng điện tử', N'Máy tính, điện thoại và thiết bị điện tử'),
(N'Tài liệu', N'Hồ sơ, giấy tờ và tài liệu'),
(N'Hàng dễ vỡ', N'Hàng hóa cần đóng gói và vận chuyển cẩn thận'),
(N'Hàng thông thường', N'Cac loại hàng hóa thông thường');
GO

INSERT INTO dbo.Addresses(ContactName, ContactPhone, Province, District, Ward, StreetAddress, Latitude, Longitude)
VALUES
(N'Kho Hà Nội', '0240000001', N'Hà Nội', N'Hoàn Kiếm', N'Tràng Tiền', N'12 Tràng Tiền', 21.0245000, 105.8560000),
(N'Trần Minh', '0901111111', N'Hà Nội', N'Cầu Giấy', N'Dịch Vọng', N'25 Xuân Thủy', 21.0362000, 105.7900000),
(N'Lê Hoa', '0902222222', N'Hưng Yên', N'Văn Lâm', N'Như Quỳnh', N'10 đường Nguyễn Bình', 20.9840000, 106.0000000),
(N'Kho trung chuyển Hải Phòng', '0225000001', N'Hải Phòng', N'Ngô Quyền', N'Máy Tơ', N'20 Lạch Tray', 20.8449000, 106.6881000);
GO

INSERT INTO dbo.Vehicles(PlateNumber, VehicleType, Brand, MaxWeight, VehicleStatus)
VALUES
('30A-12345', N'Xe tải nhỏ', N'Thaco', 1500, 'AVAILABLE'),
('15C-67890', N'Xe tải', N'Hyundai', 3000, 'AVAILABLE');
GO

INSERT INTO dbo.Drivers(UserID, VehicleID, LicenseNumber, DriverStatus, HiredAt)
SELECT u.UserID, v.VehicleID, 'GPLX-DEMO-001', 'AVAILABLE', '2025-01-10'
FROM dbo.Users u
CROSS JOIN dbo.Vehicles v
WHERE u.Email = 'driver1@logistics.local'
  AND v.PlateNumber = '30A-12345';
GO

INSERT INTO dbo.Shipments
(TrackingCode, SenderID, PickupAddressID, DeliveryAddressID, ReceiverName, ReceiverPhone,
 PackageTypeID, Weight, CODAmount, ShippingFee, CODFee, ShipmentStatus, Note)
SELECT
    'LOG2026120001',
    sender.UserID,
    pickup.AddressID,
    delivery.AddressID,
    N'Lê Hoa',
    '0902222222',
    pt.PackageTypeID,
    5.50,
    2500000,
    35000,
    10000,
    'CONFIRMED',
    N'Mẫu đơn hàng máy tính'
FROM dbo.Users sender
CROSS JOIN dbo.Addresses pickup
CROSS JOIN dbo.Addresses delivery
CROSS JOIN dbo.PackageTypes pt
WHERE sender.Email = 'customer1@logistics.local'
  AND pickup.ContactName = N'Kho Hà Nội'
  AND delivery.ContactName = N'Lê Hoa'
  AND pt.TypeName = N'Hàng điện tử';
GO

INSERT INTO dbo.Waybills(ShipmentID, WaybillCode, IssuedBy, PDFUrl)
SELECT s.ShipmentID, 'WB-LOG2026120001', u.UserID, NULL
FROM dbo.Shipments s
CROSS JOIN dbo.Users u
WHERE s.TrackingCode = 'LOG2026120001'
  AND u.Email = 'dispatcher@logistics.local';
GO

INSERT INTO dbo.ShipmentItems(ShipmentID, ItemName, Quantity, Weight, DeclaredValue, Note)
SELECT ShipmentID, N'Máy tính để bàn', 1, 5.50, 25000000, N'Đóng gói chống sốc'
FROM dbo.Shipments
WHERE TrackingCode = 'LOG2026120001';
GO

INSERT INTO dbo.Payments(ShipmentID, Amount, PaymentMethod, PaymentStatus, PaidAt, TransactionReference)
SELECT ShipmentID, 35000, 'BANK_TRANSFER', 'PAID', SYSDATETIME(), 'PAY-LOG-0001'
FROM dbo.Shipments
WHERE TrackingCode = 'LOG2026120001';
GO

INSERT INTO dbo.Routes(RouteCode, RouteName, StartAddressID, EndAddressID, PlannedStartAt, RouteStatus, CreatedBy)
SELECT
    'ROUTE-HN-001',
    N'Tuyến Hà Nội - Hưng Yên',
    a1.AddressID,
    a2.AddressID,
    DATEADD(HOUR, 2, SYSDATETIME()),
    'ASSIGNED',
    u.UserID
FROM dbo.Addresses a1
CROSS JOIN dbo.Addresses a2
CROSS JOIN dbo.Users u
WHERE a1.ContactName = N'Kho Hà Nội'
  AND a2.ContactName = N'Lê Hoa'
  AND u.Email = 'dispatcher@logistics.local';
GO

INSERT INTO dbo.RouteShipments(RouteID, ShipmentID, ShipmentRouteStatus)
SELECT r.RouteID, s.ShipmentID, 'PENDING'
FROM dbo.Routes r
CROSS JOIN dbo.Shipments s
WHERE r.RouteCode = 'ROUTE-HN-001'
  AND s.TrackingCode = 'LOG2026120001';
GO

INSERT INTO dbo.RouteStops(RouteID, RouteShipmentID, AddressID, StopOrder, StopType, StopStatus)
SELECT r.RouteID, NULL, a.AddressID, 1, 'WAREHOUSE', 'PENDING'
FROM dbo.Routes r
CROSS JOIN dbo.Addresses a
WHERE r.RouteCode = 'ROUTE-HN-001'
  AND a.ContactName = N'Kho Hà Nội';
GO

INSERT INTO dbo.RouteStops(RouteID, RouteShipmentID, AddressID, StopOrder, StopType, StopStatus)
SELECT r.RouteID, rs.RouteShipmentID, a.AddressID, 2, 'DELIVERY', 'PENDING'
FROM dbo.Routes r
JOIN dbo.RouteShipments rs ON rs.RouteID = r.RouteID
CROSS JOIN dbo.Addresses a
WHERE r.RouteCode = 'ROUTE-HN-001'
  AND a.ContactName = N'Lê Hoa';
GO

INSERT INTO dbo.DriverAssignments(RouteID, DriverID, AssignedBy, AssignmentStatus)
SELECT r.RouteID, d.DriverID, u.UserID, 'ASSIGNED'
FROM dbo.Routes r
CROSS JOIN dbo.Drivers d
CROSS JOIN dbo.Users u
WHERE r.RouteCode = 'ROUTE-HN-001'
  AND u.Email = 'dispatcher@logistics.local'
  AND d.LicenseNumber = 'GPLX-DEMO-001';
GO

INSERT INTO dbo.StatusEvents(ShipmentID, OldStatus, NewStatus, ChangedBy, Note)
SELECT s.ShipmentID, NULL, 'PENDING', u.UserID, N'Tạo đơn vận chuyển'
FROM dbo.Shipments s
CROSS JOIN dbo.Users u
WHERE s.TrackingCode = 'LOG2026120001'
  AND u.Email = 'customer1@logistics.local';
GO

INSERT INTO dbo.StatusEvents(ShipmentID, OldStatus, NewStatus, ChangedBy, Note)
SELECT s.ShipmentID, 'PENDING', 'CONFIRMED', u.UserID, N'Điều phối xác nhận đơn'
FROM dbo.Shipments s
CROSS JOIN dbo.Users u
WHERE s.TrackingCode = 'LOG2026120001'
  AND u.Email = 'dispatcher@logistics.local';
GO

INSERT INTO dbo.CODTransactions
(ShipmentID, DriverID, TransactionType, Amount, TransactionStatus, ReferenceCode, Note, RecordedBy)
SELECT s.ShipmentID, d.DriverID, 'COLLECT', 2500000, 'PENDING',
       'COD-LOG-0001', N'Khoản COD dự kiến thu khi giao hàng', u.UserID
FROM dbo.Shipments s
CROSS JOIN dbo.Drivers d
CROSS JOIN dbo.Users u
WHERE s.TrackingCode = 'LOG2026120001'
  AND d.LicenseNumber = 'GPLX-DEMO-001'
  AND u.Email = 'dispatcher@logistics.local';
GO

INSERT INTO dbo.Notifications(UserID, Title, Message, NotificationType, ReferenceType, ReferenceID)
SELECT u.UserID, N'Đơn hàng đã được xác nhận',
       N'Đơn LOG2026120001 đã được xác nhận và chuẩn bị điều phối.',
       'SHIPMENT_STATUS', 'SHIPMENT', s.ShipmentID
FROM dbo.Users u
CROSS JOIN dbo.Shipments s
WHERE u.Email = 'customer1@logistics.local'
  AND s.TrackingCode = 'LOG2026120001';
GO

/* =========================================================
   9. SAMPLE QUERIES
   ========================================================= */

-- 9.1. Danh sách đơn hàng kèm người gửi, người nhận và trạng thái.
SELECT
    s.ShipmentID,
    s.TrackingCode,
    sender.FullName AS SenderName,
    s.ReceiverName,
    s.ReceiverPhone,
    s.Weight,
    s.CODAmount,
    s.ShippingFee,
    s.ShipmentStatus,
    s.CreatedAt
FROM dbo.Shipments s
JOIN dbo.Users sender ON sender.UserID = s.SenderID
WHERE s.DeletedAt IS NULL
ORDER BY s.CreatedAt DESC;
GO

-- 9.2. Tra cứu hành trình theo mã vận đơn.
DECLARE @TrackingCode VARCHAR(30) = 'LOG2026120001';

SELECT
    s.TrackingCode,
    se.OldStatus,
    se.NewStatus,
    se.Note,
    se.CreatedAt,
    u.FullName AS UpdatedBy
FROM dbo.Shipments s
JOIN dbo.StatusEvents se ON se.ShipmentID = s.ShipmentID
LEFT JOIN dbo.Users u ON u.UserID = se.ChangedBy
WHERE s.TrackingCode = @TrackingCode
ORDER BY se.CreatedAt;
GO

-- 9.3. Danh sách tuyến và tài xế đang được phân công.
SELECT
    r.RouteCode,
    r.RouteName,
    d.DriverID,
    u.FullName AS DriverName,
    v.PlateNumber,
    da.AssignmentStatus,
    da.AssignedAt
FROM dbo.DriverAssignments da
JOIN dbo.Routes r ON r.RouteID = da.RouteID
JOIN dbo.Drivers d ON d.DriverID = da.DriverID
JOIN dbo.Users u ON u.UserID = d.UserID
LEFT JOIN dbo.Vehicles v ON v.VehicleID = d.VehicleID
WHERE da.AssignmentStatus IN ('ASSIGNED','IN_PROGRESS');
GO

-- 9.4. Tổng hợp COD theo trạng thái giao dịch.
SELECT
    TransactionStatus,
    COUNT(*) AS TotalTransactions,
    SUM(Amount) AS TotalAmount
FROM dbo.CODTransactions
GROUP BY TransactionStatus;
GO

-- 9.5. Báo cáo số đơn theo trạng thái.
SELECT
    ShipmentStatus,
    COUNT(*) AS TotalShipments
FROM dbo.Shipments
WHERE DeletedAt IS NULL
GROUP BY ShipmentStatus
ORDER BY TotalShipments DESC;
GO

PRINT N'Đã tạo database LogisticsManagement và dữ liệu mẫu thành công.';
GO
