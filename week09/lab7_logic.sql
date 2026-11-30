use sen307_25_14857;

CREATE OR REPLACE VIEW student_course_summary AS
SELECT s.student_id, s.matric_no, s.full_name,
COUNT(e.course_id) AS total_courses
FROM Student s
LEFT JOIN Enrolment e ON s.student_id = e.student_id
GROUP BY s.student_id, s.matric_no, s.full_name;
-- Use it like a table:
SELECT * FROM student_course_summary ORDER BY total_courses DESC;

-- List students who have enrolled in 3 or more courses
SELECT *
FROM student_course_summary
WHERE total_courses >= 3
ORDER BY total_courses DESC;

-- A view is better than copying the same JOIN into every query because it
-- reduces repetition, makes queries easier to maintain, and allows us to
-- reuse the same query structure whenever we need the student course summary.

DROP PROCEDURE IF EXISTS enroll_student;
DELIMITER //
CREATE PROCEDURE enroll_student(IN p_student_id INT, IN p_course_id INT)
BEGIN
IF NOT EXISTS (
SELECT 1 FROM Enrolment
WHERE student_id = p_student_id AND course_id = p_course_id
) THEN
INSERT INTO Enrolment (student_id, course_id) VALUES (p_student_id, p_course_id);
SELECT 'Enrolment successful' AS message;
ELSE
SELECT 'Student is already registered for this course' AS message;
END IF;
END //
DELIMITER ;

-- Pick a student and a course they are NOT yet enrolled in
CALL enroll_student(19, 2); -- expected: Enrolment successful


DROP TRIGGER IF EXISTS trg_enrolment_capacity;
DELIMITER //
CREATE TRIGGER trg_enrolment_capacity
BEFORE INSERT ON Enrolment
FOR EACH ROW
BEGIN
DECLARE current_count INT;
SELECT COUNT(*) INTO current_count
FROM Enrolment
WHERE course_id = NEW.course_id
AND academic_session = NEW.academic_session;
IF current_count >= 40 THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Enrolment rejected: course has reached its maximum capacity of 40
students';
END IF;
END //
DELIMITER ;

-- 1. Create 40 temporary test students
SET SESSION cte_max_recursion_depth = 1000;
INSERT INTO Student (matric_no, full_name)
WITH RECURSIVE seq(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 40)
SELECT CONCAT('CAP', LPAD(n, 4, '0')), CONCAT('Capacity Test ', n) FROM seq;
-- 2. Fill course 3 up to exactly 40 students
SET @needed = 40 - (SELECT COUNT(*) FROM Enrolment WHERE course_id = 3);
PREPARE fill FROM
'INSERT INTO Enrolment (student_id, course_id)
SELECT student_id, 3 FROM Student
WHERE matric_no LIKE ''CAP%'' ORDER BY student_id LIMIT ?';
EXECUTE fill USING @needed;
DEALLOCATE PREPARE fill;
SELECT COUNT(*) AS students_in_course_3 FROM Enrolment WHERE course_id = 3;

-- 3. The 41st enrolment must be rejected by the trigger
CALL enroll_student((SELECT student_id FROM Student WHERE matric_no = 'CAP0040'), 3);

-- 4. Remove the temporary test data
DELETE FROM Enrolment
WHERE student_id IN (SELECT student_id FROM Student WHERE matric_no LIKE 'CAP%');
DELETE FROM Student WHERE matric_no LIKE 'CAP%';
