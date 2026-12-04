-- 017: the Nursing card gets its own photo (nurse placing an IV cannula); the
-- care team card keeps the team photo.
UPDATE categories SET image = 'assets/images/ai/nurse_iv.jpg' WHERE code = 'care_nurse';
