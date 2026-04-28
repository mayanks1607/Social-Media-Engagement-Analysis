## =================================================== SUBJECTIVE QUESTIONS =================================================

-- --------------------------------------------------------------------------------------------------------------------------
## Q1. Based on user engagement and activity levels, which users would you consider the most loyal or valuable? 
-- 	   How would you reward or incentivize these users?
-- --------------------------------------------------------------------------------------------------------------------------
WITH TotalLikes AS (
    SELECT u.id, COUNT(DISTINCT l.photo_id) AS total_likes
    FROM users u
    LEFT JOIN likes l ON u.id = l.user_id
    GROUP BY u.id),
TotalComments AS (
    SELECT u.id, COUNT(DISTINCT c.photo_id) AS total_comments
    FROM users u
    LEFT JOIN comments c ON u.id = c.user_id
    GROUP BY u.id),
PhotosPosted AS (
    SELECT user_id, COUNT(id) AS total_photos_posted
    FROM photos
    GROUP BY user_id),
Followers AS (
    SELECT followee_id AS user_id, COUNT(follower_id) AS total_followers
    FROM follows
    GROUP BY followee_id),
UniqueTags AS (
    SELECT p.user_id, COUNT(DISTINCT pt.tag_id) AS unique_tags_used
    FROM photos p
    LEFT JOIN photo_tags pt ON p.id = pt.photo_id
    GROUP BY p.user_id)
SELECT u.id AS user_id, u.username,
    COALESCE(tl.total_likes, 0) AS total_likes,
    COALESCE(tc.total_comments, 0) AS total_comments,
    COALESCE(pp.total_photos_posted, 0) AS total_photos_posted,
    COALESCE(f.total_followers, 0) AS total_followers,
    COALESCE(ut.unique_tags_used, 0) AS unique_tags_used,
    (COALESCE(tl.total_likes, 0) + COALESCE(tc.total_comments, 0)) AS total_engagement
FROM users u
LEFT JOIN TotalLikes tl        ON u.id = tl.id
LEFT JOIN TotalComments tc     ON u.id = tc.id
LEFT JOIN PhotosPosted pp      ON u.id = pp.user_id
LEFT JOIN Followers f          ON u.id = f.user_id
LEFT JOIN UniqueTags ut        ON u.id = ut.user_id
WHERE COALESCE(pp.total_photos_posted, 0) > 0     -- ensures active users only
ORDER BY total_engagement DESC, total_followers DESC, total_photos_posted DESC
LIMIT 10;





-- --------------------------------------------------------------------------------------------------------------------------    
## Q2. For inactive users, what strategies would you recommend to re-engage them and encourage them to start posting or 
--     engaging again?
-- --------------------------------------------------------------------------------------------------------------------------
/*Categories users as 'Active' & 'Inactive users'*/
WITH user_category AS(
SELECT u.id
, username
, CASE
    WHEN p.id IS NULL THEN 'Inactive User'
    ELSE 'Active User'
END AS User_Category
FROM users u
LEFT JOIN photos p ON u.id=p.user_id
)
SELECT id, username
FROM user_category
WHERE User_Category = 'Inactive User'
;
-- --------------------------------------------------------------------------------------------------------------------------
## Q3. Which hashtags or content topics have the highest engagement rates? 
-- 	   How can this information guide content strategy and ad campaigns?
-- --------------------------------------------------------------------------------------------------------------------------
WITH PhotoEngagement AS (
    SELECT
        p.id AS photo_id,
        COUNT(distinct l.photo_id) AS total_likes,
        COUNT(DISTINCT c.id) AS total_comments,
        COUNT(distinct l.photo_id) + COUNT(DISTINCT c.user_id) AS total_engagement
    FROM photos p
    LEFT JOIN likes l ON p.user_id = l.user_id
    LEFT JOIN comments c ON p.user_id = c.user_id
    GROUP BY p.id),
HashtagEngagement AS (
    SELECT
        t.id AS tag_id,
        t.tag_name,
        count(pe.total_engagement) AS total_engagement,
        COUNT(DISTINCT pt.photo_id) AS total_photos,
        (count(pe.total_engagement) / COUNT(DISTINCT pt.photo_id) )AS engagement_rate
    FROM tags t
    JOIN photo_tags pt ON t.id = pt.tag_id
    JOIN PhotoEngagement pe ON pt.photo_id = pe.photo_id
    GROUP BY t.id, t.tag_name)
SELECT tag_name, total_photos, total_engagement, engagement_rate
FROM HashtagEngagement
ORDER BY total_engagement DESC
limit 10;

    
-- --------------------------------------------------------------------------------------------------------------------------
## Q4. Are there any patterns or trends in user engagement based on demographics (age, location, gender) 
-- 	   or posting times? How can these insights inform targeted marketing campaigns?
-- --------------------------------------------------------------------------------------------------------------------------
SELECT joining_year,
 follower_count,
 COUNT(DISTINCT user_id) user_count,
 ROUND(AVG(post_count),0) avg_post,
 ROUND(AVG(engagement_recieved),2) avg_engagement
 FROM (
     SELECT u.id user_id
     , username
     , year(u.created_at) joining_year
     , COUNT( DISTINCT follower_id) follower_count
     , COUNT( DISTINCT p.id) post_count
     ,(COUNT(DISTINCT c.user_id)+ COUNT(DISTINCT l.user_id)) AS engagement_recieved
     FROM users u
     LEFT JOIN follows f ON u.id=f.followee_id
     LEFT JOIN photos p ON p.user_id=f.followee_id
     LEFT JOIN comments c ON c.photo_id=p.id
     LEFT JOIN likes l ON l.photo_id=p.id
     GROUP BY 1,2
)z
GROUP BY 1,2;
WITH tag AS(
SELECT u.id user_id, username, year(u.created_at) joining_year
,tag_name
FROM users u
LEFT JOIN photos p ON u.id=p.user_id
JOIN photo_tags pt ON p.id=pt.photo_id
JOIN tags t ON pt.tag_id=t.id 
),

tag_ranking AS(
SELECT joining_year,tag_name, COUNT(user_id) user_count
, DENSE_RANK() OVER(PARTITION BY joining_year ORDER BY COUNT(user_id) DESC) tag_ranking
FROM tag
GROUP BY 1,2
)

SELECT joining_year,tag_name,user_count
FROM tag_ranking
WHERE tag_ranking<=5
;

-- --------------------------------------------------------------------------------------------------------------------------
## Q5. Based on follower counts and engagement rates, which users would be ideal candidates for influencer marketing campaigns? 
-- 	   How would you approach and collaborate with these influencers?
-- --------------------------------------------------------------------------------------------------------------------------
/*FOLLOWER COUNT OF EACH USER*/
WITH followers AS(
SELECT
   u.id user_id,
   username,
   COUNT(follower_id) AS follower_count
FROM users u
LEFT JOIN follows f ON u.id=f.followee_id
GROUP BY 1,2
),
/*ENGAGEMENT OF EACH USER*/
engagement AS(
SELECT 
   u.id AS user_id,
   username,
   p.id AS photo_id,
   (COUNT(DISTINCT c.user_id)+ COUNT(DISTINCT l.user_id)) AS engagement_recieved
FROM users u
LEFT JOIN photos p ON u.id=p.user_id
LEFT JOIN comments c ON c.photo_id=p.id
LEFT JOIN likes l ON l.photo_id=p.id
GROUP BY 1,2,3
),
/*POTENTIAL INFLUENCERS*/
influencers AS(
SELECT 
  f.user_id,
  f.username,
  follower_count,
  (SUM(engagement_recieved)/follower_count) avg_engagement_rate
FROM followers f
JOIN engagement e ON f.user_id=e.user_id
GROUP BY 1,2,3
)
SELECT * FROM influencers 
ORDER BY 3 DESC, 4 DESC
LIMIT 5;
-- --------------------------------------------------------------------------------------------------------------------------
## Q6. Based on user behavior and engagement data, 
-- 	   how would you segment the user base for targeted marketing campaigns or personalized recommendations?
-- --------------------------------------------------------------------------------------------------------------------------
WITH engagement AS(
SELECT u.id AS user_id
,username
,p.id AS photo_id
,(COUNT(DISTINCT c.user_id)+ COUNT(DISTINCT l.user_id)) AS engagement_received
FROM users u
LEFT JOIN photos p ON u.id=p.user_id
LEFT JOIN comments c ON c.photo_id=p.id
LEFT JOIN likes l ON l.photo_id=p.id
GROUP BY 1,2,3
),
/*ACTIVITY OF EACH USER*/
activity AS(
SELECT u.id AS user_id
,username
,(COUNT(DISTINCT c.photo_id)+COUNT(DISTINCT l.photo_id)) AS total_activity
FROM users u
LEFT JOIN comments c ON c.user_id=u.id
LEFT JOIN likes l ON l.user_id=u.id
GROUP BY 1,2
), 
/*CATEGORISING USER ON ENGAGEMENT AND ACTIVITY STATUS*/
user_segment AS(
SELECT e.user_id
    , e.username
    , SUM(engagement_received) engagement_received
    , total_activity
    , CASE
        WHEN total_activity = 0 THEN 'No Activity'
        WHEN total_activity >= 250 THEN 'High Activity'
        WHEN total_activity < 150 THEN "Low Activity"
        WHEN total_activity BETWEEN 150 AND 250 THEN 'Moderate Activity'
    END AS activity_category
    ,     CASE
		WHEN SUM(engagement_received) = 0 THEN 'No Engagement'
		WHEN SUM(engagement_received) >= 300 THEN 'High Engagement'
		WHEN SUM(engagement_received) < 200 THEN 'Low Engagement'
		WHEN SUM(engagement_received) BETWEEN 200 AND 300 THEN 'Moderate Engagement'
	END AS engagement_category
FROM engagement e
JOIN activity a ON e.user_id=a.user_id
GROUP BY 1,2,4
)
/*MAIN QUERY*/
SELECT user_id
    , username
    , engagement_received
    , total_activity
    , CONCAT(activity_category,' ', engagement_category) user_category
FROM user_segment;


-- --------------------------------------------------------------------------------------------------------------------------    
## Q7. If data on ad campaigns (impressions, clicks, conversions) is available, how would you measure their effectiveness 
--     and optimize future campaigns?
-- --------------------------------------------------------------------------------------------------------------------------

-- ****** Answere is in the pdf file ******

-- --------------------------------------------------------------------------------------------------------------------------    
## Q8. How can you use user activity data to identify potential brand ambassadors or advocates who could help promote 
--     Instagram's initiatives or events?
-- --------------------------------------------------------------------------------------------------------------------------
WITH followers AS(
SELECT u.id user_id
, username
, COUNT(follower_id) AS follower_count
FROM users u 
LEFT JOIN follows f ON u.id=f.followee_id
GROUP BY 1,2
),

-- ENGAGEMENT OF EACH USER 
engagement AS(
SELECT u.id AS user_id
,username
,p.id AS photo_id
,COUNT(DISTINCT c.user_id) comments
, COUNT(DISTINCT l.user_id) likes 
FROM users u 
LEFT JOIN photos p ON u.id=p.user_id
LEFT JOIN comments c ON c.photo_id=p.id
LEFT JOIN likes l ON l.photo_id=p.id
GROUP BY 1,2,3
)

-- potential brand ambassadors  
SELECT f.user_id
, f.username
, follower_count
, SUM(comments) + SUM(likes) total_likes
FROM followers f 
JOIN engagement e ON f.user_id=e.user_id
WHERE follower_count = (SELECT MAX(follower_count) FROM followers)
GROUP BY 1,2,3 
ORDER BY 4 DESC LIMIT 4;

-- --------------------------------------------------------------------------------------------------------------------------    
## Q9. How would you approach this problem, if the objective and subjective questions weren't given?
-- --------------------------------------------------------------------------------------------------------------------------

-- ****** Answere is in the pdf file ******

-- --------------------------------------------------------------------------------------------------------------------------
## Q10. Assuming there's a "User_Interactions" table tracking user engagements, how can you update the "Engagement_Type" 
--      column to change all instances of "Like" to "Heart" to align with Instagram's terminology?
-- --------------------------------------------------------------------------------------------------------------------------

-- ****** Answere is in the pdf file ******

