## =================================================== OBJECTIVE QUESTIONS ==================================================

-- --------------------------------------------------------------------------------------------------------------------------

## Q1. Are there any tables with duplicate or missing null values? If so, how would you handle them?

-- --------------------------------------------------------------------------------------------------------------------------

-- Checking for DUPLICATE values in the users table


## 1.1 Duplicate usernames in users
SELECT username, COUNT(*) AS duplicate_count
FROM users
GROUP BY username
HAVING COUNT(*) > 1;
## 1.2 Logical duplicates in likes
SELECT 
user_id, photo_id, COUNT(*) AS duplicate_count
FROM likes
GROUP BY user_id, photo_id
HAVING COUNT(*) > 1;                                 
## 1.3 Logical duplicates in follows
SELECT 
follower_id, followee_id, COUNT(*) AS duplicate_count
FROM follows
GROUP BY follower_id, followee_id
HAVING COUNT(*) > 1;

-- NO DUPLICATES FOUND IN USERS, LIKES AND FOLLOWS 

--  Checking for NULL values in the users table

## 2.1 Critical columns in users
SELECT *
FROM users
WHERE id IS NULL;

## 2.2 Critical columns in photos
SELECT *
FROM photos
WHERE id IS NULL;

## 2.3 Interaction tables (likes, comments)
SELECT *
FROM likes
WHERE user_id IS NULL;

SELECT *
FROM comment
WHERE user_id IS NULL;

-- --------------------------------------------------------------------------------------------------------------------------
## Q2. What is the distribution of user activity levels (e.g., number of posts, likes, comments) across the user base?
-- --------------------------------------------------------------------------------------------------------------------------
SELECT u.id AS user_id
,username
,COUNT(DISTINCT p.id) AS photos_posted
,COUNT(DISTINCT pt.tag_id) AS tags_used
,COUNT(DISTINCT c.photo_id) AS comments_made
,COUNT(DISTINCT l.photo_id) AS likes_done
FROM users u
LEFT JOIN photos p ON p.user_id=u.id
LEFT JOIN comments c ON c.user_id=u.id
LEFT JOIN likes l ON l.user_id=u.id
LEFT JOIN photo_tags pt ON pt.photo_id=p.id
GROUP BY 1,2;


-- --------------------------------------------------------------------------------------------------------------------------
## Q3. Calculate the average number of tags per post (photo_tags and photos tables).
-- --------------------------------------------------------------------------------------------------------------------------
SELECT ROUND(AVG(tag_count),2) AS avg_tag_per_post
FROM 
    (SELECT photo_id, COUNT(DISTINCT tag_id) AS tag_count
     FROM photo_tags
     GROUP BY 1
     )Z;

-- --------------------------------------------------------------------------------------------------------------------------
## Q4. Identify the top users with the highest engagement rates (likes, comments) on their posts and rank them.
-- --------------------------------------------------------------------------------------------------------------------------

WITH engagement AS(
SELECT u.id
	,username
    ,p.id AS photo_id
    ,COUNT(DISTINCT l.user_id) AS likes
    ,COUNT(DISTINCT c.user_id) AS comments
FROM users u
LEFT JOIN photos p ON u.id=p.user_id
JOIN likes l ON l.photo_id=p.id
JOIN comments c ON c.photo_id=p.id
GROUP BY 1,2,3
)
/*MAIN QUERY adding likes and comment for each user and  then ranking them*/
SELECT id
,username
,(likes+comments) AS total_engagement_rank
,DENSE_RANK() OVER( ORDER BY (likes+comments) DESC) AS engagement_rank
FROM engagement;


-- --------------------------------------------------------------------------------------------------------------------------
## Q5. Which users have the highest number of followers and followings?
-- --------------------------------------------------------------------------------------------------------------------------
/*Highest no of followers*/
SELECT id,username,followers_count
FROM (
	   SELECT id
       ,username
       ,COUNT(follower_id) AS followers_count
       ,DENSE_RANK() OVER(ORDER BY COUNT(follower_id)DESC) AS count_rank
       FROM users u
       LEFT JOIN follows f ON u.id=f.followee_id
       GROUP BY 1,2
) z
WHERE count_rank=1
ORDER BY 1;
/*HIGHEST NO. OF FOLLOWINGS*/
SELECT id,username,followings_count
FROM (
	   SELECT id
       ,username
       ,COUNT(followee_id) AS followings_count
       ,DENSE_RANK() OVER(ORDER BY COUNT(followee_id)DESC) AS count_rank
       FROM users u
       LEFT JOIN follows f ON u.id=f.follower_id
       GROUP BY 1,2
) z
WHERE count_rank=1
ORDER BY 1;
-- --------------------------------------------------------------------------------------------------------------------------
## Q6. Calculate the average engagement rate (likes, comments) per post for each user.
-- --------------------------------------------------------------------------------------------------------------------------
WITH engagement AS(
SELECT u.id
	,username
    ,p.id AS photo_id
    ,COUNT(DISTINCT l.user_id) AS likes
    ,COUNT(DISTINCT c.user_id) AS comments
FROM users u
LEFT JOIN photos p ON u.id=p.user_id
LEFT JOIN likes l ON l.photo_id=p.id
LEFT JOIN comments c ON c.photo_id=p.id
GROUP BY 1,2,3
)

/*Main query to calculATE the avg enagagement rate*/
/*Engagement = likes +comments*/
/*Engagement rate = (engagement/count of photo_id)*/
SELECT id,username
,COALESCE(ROUND((SUM(likes+comments)/COUNT(DISTINCT photo_id)),2),0)AS avg_engagement
FROM engagement
GROUP BY 1,2
ORDER BY 3 DESC, 1 ASC;
-- --------------------------------------------------------------------------------------------------------------------------    
## Q7. Get the list of users who have never liked any post (users and likes tables)
-- --------------------------------------------------------------------------------------------------------------------------
SELECT id, username
FROM users u 
LEFT JOIN likes l ON l.user_id=u.id
GROUP BY 1,2 HAVING COUNT(DISTINCT photo_id)=0;

-- ------------------------------------------------------------------------------------------------------------------------------------    
## Q8. How can you leverage user-generated content (posts, hashtags, photo tags) to create more personalized and engaging ad campaigns?
-- ------------------------------------------------------------------------------------------------------------------------------------
/*finding out tag_name for each photos liked by user*/
WITH tag_name AS(
SELECT l.user_id,tag_name,l.photo_id
FROM likes l
LEFT JOIN photo_tags pt ON pt.photo_id=l.photo_id
LEFT JOIN tags t ON pt.tag_id=t.id
),
/*giving tag_category to each tag_name to better understand the user liking*/
tag_category AS(
SELECT id tag_id,tag_name
, CASE WHEN tag_name IN ('happy', 'smile') THEN 'Joy-Emotions'
	WHEN tag_name IN ('stunning', 'dreamy') THEN 'Aesthetics'
    WHEN tag_name IN ('delicious', 'food', 'foodie') THEN 'Food'
    WHEN tag_name IN ('concert', 'party', 'drunk', 'lol', 'fun') THEN 'Party & Fun'
    WHEN tag_name IN ('beauty', 'hair') THEN 'Beauty'
    WHEN tag_name IN ('landscape', 'sunrise', 'sunset', 'beach') THEN 'Landscape'
    WHEN tag_name IN ('fashion', 'style') THEN 'Fashion'
    WHEN tag_name = 'photography' THEN 'Photography'
    ELSE NULL
END AS tag_category
FROM tags
),
/*counting the no of likes a user did in eachcategory and then ranking it*/
likes_per_category AS (
SELECT user_id
,tag_category
,COUNT(photo_id) AS likes_done
,DENSE_RANK() OVER(PARTITION BY user_id ORDER BY COUNT(photo_id) DESC) AS likes_rank
FROM tag_name tn
JOIN tag_category tc ON tn.tag_name=tc.tag_name
GROUP BY 1,2
ORDER BY 1,3 DESC
)
SELECT user_id,tag_category,likes_done
FROM likes_per_category a
WHERE likes_rank<=3;

-- --------------------------------------------------------------------------------------------------------------------------    
## Q9. Are there any correlations between user activity levels and specific content types (e.g., photos, videos, reels)? How 
--     can this information guide content creation and curation strategies?
-- --------------------------------------------------------------------------------------------------------------------------
SELECT 
    u.photo_uploads,
    ROUND(AVG(IFNULL(e.total_likes,0) + IFNULL(e.total_comments,0)),0) 
        AS average_engagement
FROM
(
    SELECT 
        u.id AS user_id,
        COUNT(p.id) AS photo_uploads
    FROM users u
    LEFT JOIN photos p 
        ON u.id = p.user_id
    GROUP BY u.id
) u
LEFT JOIN
(
    SELECT 
        p.user_id,
        COUNT(DISTINCT l.photo_id) AS total_likes,
        COUNT(DISTINCT c.id) AS total_comments
    FROM photos p
    LEFT JOIN likes l 
        ON p.id = l.photo_id
    LEFT JOIN comments c 
        ON p.id = c.photo_id
    GROUP BY p.user_id
) e
ON u.user_id = e.user_id
GROUP BY u.photo_uploads
ORDER BY u.photo_uploads;







-- --------------------------------------------------------------------------------------------------------------------------
## Q10. Calculate the total number of likes, comments, and photo tags for each user.
-- --------------------------------------------------------------------------------------------------------------------------
SELECT user_id, username, SUM(likes) likes,SUM(comments) comments,SUM(tags) tags
FROM (
    SELECT u.id AS user_id
        ,username
        ,p.id AS photo_id
        ,COUNT(DISTINCT l.user_id)AS likes
        ,COUNT(DISTINCT c.id) AS comments
        ,COUNT(DISTINCT pt.tag_id) AS tags
    FROM users u
    JOIN photos p ON u.id=p.user_id
    JOIN photo_tags pt ON p.id=pt.photo_id
    JOIN likes l ON pt.photo_id=l.photo_id
    JOIN comments c ON pt.photo_id=c.photo_id
    GROUP BY 1,2,3
) z
GROUP BY 1,2;


-- --------------------------------------------------------------------------------------------------------------------------
## Q11. Rank users based on their total engagement (likes, comments, shares) over a month.
-- --------------------------------------------------------------------------------------------------------------------------
WITH engagement AS (
SELECT u.id AS user_id
,username
,MONTH(p.created_dat) 'month'
,YEAR(p.created_dat) 'year'
,p.id as photo_id
,(COUNT(DISTINCT c.user_id)+ COUNT(DISTINCT l.user_id)) AS engagement_recieved
FROM users u
LEFT JOIN photos p ON u.id=p.user_id
LEFT JOIN comments c ON c.photo_id=p.id
LEFT JOIN likes l ON l.photo_id=p.id
GROUP BY 1,2,3,4,5
)
SELECT user_id, username, 'year', 'month',SUM(engagement_recieved) AS total_engagement 
,DENSE_RANK() OVER(ORDER BY SUM(engagement_recieved) DESC) AS engagement_rank
FROM engagement
GROUP BY 1,2,3,4;

-- --------------------------------------------------------------------------------------------------------------------------
## Q12. Retrieve the hashtags that have been used in posts with the highest average number of likes.
-- 		Use a CTE to calculate the average likes for each hashtag first.
-- --------------------------------------------------------------------------------------------------------------------------
WITH tag_name_and_likes AS (
SELECT t.id tag_id
,tag_name
,pt.photo_id
,COUNT( DISTINCT l.user_id) total_likes
,AVG(COUNT(DISTINCT l.user_id)) OVER(PARTITION BY t.id) AS avg_likes
FROM tags t
LEFT JOIN photo_tags pt on t.id=pt.tag_id
JOIN likes l ON l.photo_id=pt.photo_id
GROUP BY 1,2,3
)

SELECT DISTINCT tag_id,tag_name
FROM tag_name_and_likes
WHERE avg_likes IN (SELECT MAX(avg_likes) FROM tag_name_and_likes)
ORDER BY 1;


-- --------------------------------------------------------------------------------------------------------------------------
## Q13. Retrieve the users who have started following someone after being followed by that person
-- --------------------------------------------------------------------------------------------------------------------------
SELECT f1.follower_id AS user1_as_follower
,f1.followee_id AS user2_as_following
,f1.created_at as followed_at
,f2.follower_id AS user2_as_follower
,f2.followee_id AS user1_as_following
,f2.created_at AS followed_back_at
FROM follows f1
JOIN follows f2 ON f1. followee_id=f2.follower_id
AND f1.follower_id=f2.followee_id
WHERE f2.created_at<f1.created_at
ORDER BY 1;










                              
                                
