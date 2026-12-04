-- 016: the double room (ch2) has its own bathroom; say so in the room description.
UPDATE services SET desc_ar = 'شخصين في الغرفة، والغرفة بحمام، ولازم يكونوا نفس النوع (رجال مع رجال، سيدات مع سيدات)',
                    desc_en = 'Two people in the room, with its own bathroom, same gender (men with men, women with women).'
WHERE code = 'ch2';
