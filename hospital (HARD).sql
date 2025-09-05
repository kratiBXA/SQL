CREATE TABLE Patients (
    PatientID INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    Name VARCHAR(255) NOT NULL,
    DOB DATE,
    Gender ENUM('Male', 'Female', 'Others') NOT NULL,
    ContactInfo VARCHAR(255)
);
INSERT INTO Patients (Name, DOB, Gender, ContactInfo) VALUES
('John Doe', '1985-04-12', 'Male', '55512345670'),
('Jane Smith', '1990-07-23', 'Female', '55512345670'),
('Alex Johnson', '2000-01-15', 'Others', '5555557890'),
('Maria Garcia', '1978-11-30', 'Female', '5552345678'),
('Michael Brown', '1965-06-09', 'Male', '5556781234');
SELECT * FROM Patients;
 
CREATE TABLE Doctors (
    DoctorID INT PRIMARY KEY AUTO_INCREMENT,
    Name VARCHAR(100) NOT NULL,
    Specialty VARCHAR(100) NOT NULL,
    AvailableSlots INT NOT NULL
);
INSERT INTO Doctors (Name, Specialty, AvailableSlots) VALUES
('Dr. Amanda Ray', 'Cardiology', 5),
('Dr. Kevin Lee', 'Orthopedics', 3),
('Dr. Sarah Patel', 'Radiology', 4),
('Dr. Michael Tan', 'Dermatology', 6);
 
 SELECT * FROM Doctors;
 
CREATE TABLE Appointments (
    AppointmentID INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    PatientID INT NOT NULL,
    DoctorID INT NOT NULL,
    AppointmentDate DATETIME NOT NULL,
    Status ENUM('Scheduled', 'Completed', 'Cancelled', 'No Show') NOT NULL DEFAULT 'Scheduled',
    FOREIGN KEY (PatientID) REFERENCES Patients(PatientID),
    FOREIGN KEY (DoctorID) REFERENCES Doctors(DoctorID)
);
INSERT INTO Appointments (PatientID, DoctorID, AppointmentDate, Status) VALUES
(1, 1, '2025-09-10 10:00:00', 'Scheduled'),
(2, 2, '2025-09-11 14:30:00', 'Completed'),
(3, 3, '2025-09-12 09:00:00', 'Cancelled'),
(1, 2, '2025-09-15 16:00:00', 'Scheduled');

SELECT * FROM Appointments;
 
CREATE TABLE TreatmentTypes (
    TreatmentTypeID INT PRIMARY KEY AUTO_INCREMENT,
    TreatmentName VARCHAR(100),
    Cost DECIMAL(10,2)
);
INSERT INTO TreatmentTypes (TreatmentName, Cost) VALUES
('X-Ray', 120.00),
('MRI Scan', 600.00),
('Blood Test', 80.00),
('Physical Therapy', 150.00),
('Vaccination', 50.00);

SELECT * FROM TreatmentTypes;
 
CREATE TABLE Treatments (
    TreatmentID INT PRIMARY KEY AUTO_INCREMENT,
    AppointmentID INT,
    TreatmentTypeID INT,
    Notes TEXT,
    FOREIGN KEY (AppointmentID) REFERENCES Appointments(AppointmentID),
    FOREIGN KEY (TreatmentTypeID) REFERENCES TreatmentTypes(TreatmentTypeID)
);
INSERT INTO Treatments (AppointmentID, TreatmentTypeID, Notes) VALUES
(1, 1, 'Chest area x-ray due to persistent cough'),
(1, 3, 'Routine blood panel requested'),
(2, 2, 'MRI ordered to investigate chronic knee pain');

SELECT * FROM Treatments;
 
CREATE TABLE Billing (
    BillID INT PRIMARY KEY AUTO_INCREMENT,
    PatientID INT NOT NULL,
    TotalAmount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    PaymentStatus ENUM('Pending', 'Paid', 'Partial') NOT NULL DEFAULT 'Pending',
    FOREIGN KEY (PatientID) REFERENCES Patients(PatientID)
);
INSERT INTO Billing (PatientID, TotalAmount, PaymentStatus) VALUES
(1, 350.00, 'Pending'),
(2, 600.00, 'Paid'),
(3, 200.00, 'Partial');

SELECT * FROM Billing;
DELIMITER $$

-- Procedure
CREATE PROCEDURE BookAppointment (
    IN p_PatientID INT,
    IN p_DoctorID INT,
    IN p_AppointmentDate DATETIME
)
BEGIN
    DECLARE v_slots INT;
    SELECT AvailableSlots INTO v_slots
    FROM Doctors
    WHERE DoctorID = p_DoctorID;

    IF v_slots > 0 THEN
        INSERT INTO Appointments (PatientID, DoctorID, AppointmentDate, Status)
        VALUES (p_PatientID, p_DoctorID, p_AppointmentDate, 'Scheduled');
        UPDATE Doctors
        SET AvailableSlots = AvailableSlots - 1
        WHERE DoctorID = p_DoctorID;

        SELECT 'Appointment booked successfully.' AS Message;
    ELSE
        SELECT 'Error: No available slots for the selected doctor.' AS Message;
    END IF;
END $$

DELIMITER ;

call BookAppointment (1, 2 ,'2025-09-13');

SELECT * FROM Appointments;

DELIMITER $$

CREATE PROCEDURE GenerateBill (
    IN p_PatientID INT
)
BEGIN
    DECLARE total_amount DECIMAL(10,2);
    SELECT SUM(tt.Cost) INTO total_amount
    FROM Treatments t
    JOIN Appointments a ON t.AppointmentID = a.AppointmentID
    JOIN TreatmentTypes tt ON t.TreatmentTypeID = tt.TreatmentTypeID
    WHERE a.PatientID = p_PatientID;

    IF total_amount IS NULL THEN
        SET total_amount = 0.00;
    END IF;

    INSERT INTO Billing (PatientID, TotalAmount, PaymentStatus)
    VALUES (p_PatientID, total_amount, 'Pending');

    SELECT CONCAT('Bill generated. Total: $', total_amount) AS Message;
END $$

DELIMITER ;

CALL GenerateBill(1);

-- trigger

DELIMITER $$

CREATE TRIGGER trg_DecrementAvailableSlots
AFTER INSERT ON Appointments
FOR EACH ROW
BEGIN
    UPDATE Doctors
    SET AvailableSlots = AvailableSlots - 1
    WHERE DoctorID = NEW.DoctorID;
END $$

DELIMITER ;

insert into Appointments 
(PatientID, DoctorID, AppointmentDate, Status) VALUES
(1, 1, '2025-09-10 10:00:00', 'Scheduled');

select * from Doctors;

DELIMITER $$

CREATE TRIGGER trg_UpdateBillingAfterTreatment
AFTER INSERT ON Treatments
FOR EACH ROW
BEGIN
    DECLARE total_amount DECIMAL(10,2);
    DECLARE p_patient_id INT;

    SELECT PatientID INTO p_patient_id
    FROM Appointments
    WHERE AppointmentID = NEW.AppointmentID;

    SELECT SUM(tt.Cost) INTO total_amount
    FROM Treatments t
    JOIN Appointments a ON t.AppointmentID = a.AppointmentID
    JOIN TreatmentTypes tt ON t.TreatmentTypeID = tt.TreatmentTypeID
    WHERE a.PatientID = p_patient_id;

    UPDATE Billing
    SET TotalAmount = total_amount
    WHERE PatientID = p_patient_id;
END $$

DELIMITER ;

INSERT INTO Treatments (AppointmentID, TreatmentTypeID, Notes) VALUES
(1, 1, 'Chest area x-ray due to persistent cough');

select * from Billing;

DELIMITER $$
START TRANSACTION;
 
SET available := (SELECT AvailableSlots FROM Doctors WHERE DoctorID = 2);
 
IF available > 0 THEN
   
    INSERT INTO Appointments (PatientID, DoctorID, AppointmentDate, Status)
    VALUES (2, 2, '2025-09-11 14:30:00', 'Completed');
 
    SET appointmentId := LAST_INSERT_ID();
 
    INSERT INTO Treatments (AppointmentID, TreatmentTypeID, Notes)
    VALUES (appointmentId, 2, 'Initial blood test before diagnosis');
 
    UPDATE Doctors SET AvailableSlots = AvailableSlots - 1
    WHERE DoctorID = 2;
 
    COMMIT;
ELSE
    ROLLBACK;
END IF;
DELIMITER ;

INSERT INTO Appointments (PatientID, DoctorID, AppointmentDate, Status) VALUES
(2, 2, '2025-09-11 14:30:00', 'Completed');

select * from Appointments;

SELECT 
    a.AppointmentID,
    p.Name AS PatientName,
    d.Name AS DoctorName,
    d.Specialty,
    a.AppointmentDate,
    a.Status
FROM Appointments a
JOIN Patients p ON a.PatientID = p.PatientID
JOIN Doctors d ON a.DoctorID = d.DoctorID;


SELECT 
    p.PatientID,
    p.Name AS PatientName,
    b.TotalAmount,
    b.PaymentStatus
FROM Billing b
JOIN Patients p ON b.PatientID = p.PatientID;

SELECT 
    d.Name AS DoctorName,
    p.Name AS PatientName,
    tt.TreatmentName,
    tt.Cost,
    t.Notes,
    a.AppointmentDate
FROM Treatments t
JOIN TreatmentTypes tt ON t.TreatmentTypeID = tt.TreatmentTypeID
JOIN Appointments a ON t.AppointmentID = a.AppointmentID
JOIN Patients p ON a.PatientID = p.PatientID
JOIN Doctors d ON a.DoctorID = d.DoctorID
WHERE d.DoctorID = 2;


