USE ipl;
SHOW TABLES;

# 1.List the different dtypes of columns in table “ball_by_ball” (using information schema)
SELECT 
    COLUMN_NAME, 
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'ipl'   
  AND TABLE_NAME = 'ball_by_ball';

#2.What is the total number of runs scored in 1st season by RCB (bonus: also include the extra runs using the extra runs table)
-- Total runs scored by RCB in the 1st season including extra runs

SELECT 
    SUM(COALESCE(b.Runs_Scored,0)) AS runs_from_balls,
    SUM(COALESCE(e.Extra_Runs,0)) AS extra_runs,
    SUM(COALESCE(b.Runs_Scored,0)) + SUM(COALESCE(e.Extra_Runs,0)) AS total_runs_with_extras
FROM Ball_by_Ball b
JOIN Matches m 
    ON b.Match_Id = m.Match_Id
LEFT JOIN Extra_Runs e 
    ON e.Match_Id = b.Match_Id
    AND e.Over_Id = b.Over_Id
    AND e.Ball_Id = b.Ball_Id
    AND e.Innings_No = b.Innings_No
WHERE m.Season_Id = 6       
  AND b.Team_Batting = 2;    

#3.How many players were more than the age of 25 during season 2014?
SELECT 
    COUNT(DISTINCT p.Player_Id) AS Players_Above_25
FROM player_match pm
JOIN player p 
    ON pm.Player_Id = p.Player_Id
JOIN matches m 
    ON pm.Match_Id = m.Match_Id
WHERE YEAR(m.Match_Date) = 2014
  AND TIMESTAMPDIFF(YEAR, p.DOB, m.Match_Date) > 25;
  
#4.How many matches did RCB win in 2013
SELECT 
    COUNT(*) AS RCB_Wins_2013
FROM matches m
JOIN team t 
    ON m.Match_Winner = t.Team_Id
JOIN season s 
    ON m.Season_Id = s.Season_Id
WHERE s.Season_Year = 2013
  AND t.Team_Name = 'Royal Challengers Bangalore';
  
  #5.List the top 10 players according to their strike rate in the last 4 seasons
SELECT 
    p.Player_Name,
    ROUND((SUM(b.Runs_Scored) / COUNT(*)) * 100, 2) AS Strike_Rate
FROM ball_by_ball b
JOIN matches m 
    ON b.Match_Id = m.Match_Id
JOIN player p 
    ON b.Striker = p.Player_Id
JOIN season s 
    ON m.Season_Id = s.Season_Id
WHERE s.Season_Year >= (SELECT MAX(Season_Year) - 3 FROM season)   
GROUP BY p.Player_Name
HAVING COUNT(*) > 0
ORDER BY Strike_Rate DESC
LIMIT 10;

#6.What are the average runs scored by each batsman considering all the seasons?
SELECT
  p.Player_Name,
  ROUND( AVG(s.season_runs), 0 ) AS avg_runs
FROM (
  SELECT
    b.Striker        AS player_id,
    m.Season_Id      AS season_id,
    SUM(b.Runs_Scored) AS season_runs
  FROM ball_by_ball b
  JOIN matches m ON b.Match_Id = m.Match_Id
  GROUP BY b.Striker, m.Season_Id
) s
JOIN player p ON s.player_id = p.Player_Id
GROUP BY p.Player_Name
ORDER BY avg_runs DESC;

#7. What are the average wickets taken by each bowler considering all the seasons?
SELECT 
    p.Player_Name,
    ROUND(COUNT(w.Player_Out) * 1.0 / COUNT(DISTINCT s.Season_Id), 2) AS Avg_wicket
FROM 
    Wicket_Taken w
JOIN Ball_by_Ball b 
    ON w.Match_Id = b.Match_Id 
   AND w.Over_Id = b.Over_Id 
   AND w.Ball_Id = b.Ball_Id
JOIN Player p 
    ON b.Bowler = p.Player_Id
JOIN Matches m 
    ON b.Match_Id = m.Match_Id
JOIN Season s 
    ON m.Season_Id = s.Season_Id
GROUP BY 
    p.Player_Name
ORDER BY 
    Avg_wicket DESC;

#8.List all the players who have average runs scored greater than the overall average and who have taken wickets greater than the overall average

#List of Players Whose Average Runs and Average Wickets Exceed the Overall Averages
WITH Player_Runs AS (
    SELECT 
        p.Player_Id,
        p.Player_Name,
        SUM(b.Runs_Scored) * 1.0 / COUNT(DISTINCT m.Season_Id) AS Avg_Runs
    FROM Ball_by_Ball b
    JOIN Player p ON b.Striker = p.Player_Id
    JOIN Matches m ON b.Match_Id = m.Match_Id
    GROUP BY p.Player_Id, p.Player_Name
),

Player_Wickets AS (
    SELECT 
        b.Bowler AS Player_Id,
        COUNT(w.Player_Out) * 1.0 / COUNT(DISTINCT m.Season_Id) AS Avg_Wickets
    FROM Ball_by_Ball b
    JOIN Wicket_Taken w
        ON b.Match_Id = w.Match_Id
        AND b.Over_Id = w.Over_Id
        AND b.Ball_Id = w.Ball_Id
        AND b.Innings_No = w.Innings_No
    JOIN Matches m ON b.Match_Id = m.Match_Id
    GROUP BY b.Bowler
),

Overall_Avg AS (
    SELECT 
        (SELECT AVG(Avg_Runs) FROM Player_Runs) AS Overall_Avg_Runs,
        (SELECT AVG(Avg_Wickets) FROM Player_Wickets) AS Overall_Avg_Wickets
)

SELECT 
    pr.Player_Id,
    pr.Player_Name,
    pr.Avg_Runs AS Player_Avg_Runs_Per_Season,
    COALESCE(pw.Avg_Wickets, 0) AS Player_Avg_Wickets_Per_Season,
    oa.Overall_Avg_Runs,
    oa.Overall_Avg_Wickets
FROM Player_Runs pr
LEFT JOIN Player_Wickets pw ON pr.Player_Id = pw.Player_Id
CROSS JOIN Overall_Avg oa
WHERE 
    pr.Avg_Runs > oa.Overall_Avg_Runs
AND COALESCE(pw.Avg_Wickets, 0) > oa.Overall_Avg_Wickets
ORDER BY pr.Avg_Runs DESC;

#9 .Create a table rcb_record table that shows the wins and losses of RCB in an individual venue.
DROP TABLE IF EXISTS rcb_record_table;

CREATE TABLE IF NOT EXISTS rcb_record_table AS
WITH rcb_record AS 
(
    SELECT m.Venue_Id, v.Venue_Name,
    SUM(CASE WHEN Match_Winner = 2 THEN 1 ELSE 0 END) AS Win_record,
    SUM(CASE WHEN Match_Winner != 2 THEN 1 ELSE 0 END) AS Loss_record
    FROM matches m
    JOIN venue v
    ON m.Venue_Id = v.Venue_Id
    WHERE (Team_1 = 2 OR Team_2 = 2) AND m.Outcome_type != 2
    GROUP BY m.Venue_Id, v.Venue_Name
)

SELECT *, Win_record + Loss_record AS Total_Played,
ROUND((Win_record/(Win_record + Loss_record))*100,2) AS Win_percentage,
ROUND((Loss_record/(Win_record + Loss_record))*100,2) AS Loss_percentage
FROM rcb_record
ORDER BY Venue_Id;
SELECT * FROM rcb_record_table ORDER BY Venue_Id;

#10. What is the impact of bowling style on wickets taken?
SELECT 
    bs.Bowling_skill AS Bowling_Style,
    COUNT(*) AS Total_Wickets
FROM Wicket_Taken wt
JOIN Ball_by_Ball bb 
    ON wt.Match_Id = bb.Match_Id 
    AND wt.Over_Id = bb.Over_Id 
    AND wt.Ball_Id = bb.Ball_Id
    AND wt.Innings_No = bb.Innings_No
JOIN Player p
    ON bb.Bowler = p.Player_Id
JOIN Bowling_Style bs
    ON p.Bowling_skill = bs.Bowling_Id
GROUP BY bs.Bowling_skill
ORDER BY Total_Wickets DESC;

#11.Write the SQL query to provide a status of whether the performance of the team is better than the previous year's performance on the basis of the number of runs scored by the team in the season and the number of wickets taken 
WITH season_stats AS (
    SELECT 
        m.Season_Id,
        b.Team_Batting AS Team_Id,
        SUM(b.Runs_Scored) AS Total_Runs,
        COUNT(w.Player_Out) AS Total_Wickets
    FROM Matches m
    JOIN Ball_by_Ball b ON m.Match_Id = b.Match_Id
    LEFT JOIN Wicket_Taken w 
        ON m.Match_Id = w.Match_Id 
        AND b.Over_Id = w.Over_Id 
        AND b.Ball_Id = w.Ball_Id 
        AND b.Innings_No = w.Innings_No
    GROUP BY m.Season_Id, b.Team_Batting
),
season_compare AS (
    SELECT 
        s1.Season_Id,
        s1.Team_Id,
        s1.Total_Runs,
        s1.Total_Wickets,
        s2.Total_Runs AS Prev_Runs,
        s2.Total_Wickets AS Prev_Wickets
    FROM season_stats s1
    LEFT JOIN season_stats s2 
        ON s1.Team_Id = s2.Team_Id 
        AND s1.Season_Id = s2.Season_Id + 1
)
SELECT 
    t.Team_Name,
    s.Season_Id,
    s.Total_Runs,
    s.Total_Wickets,
    COALESCE(s.Prev_Runs, 0) AS Prev_Year_Runs,
    COALESCE(s.Prev_Wickets, 0) AS Prev_Year_Wickets,
    CASE 
        WHEN s.Prev_Runs IS NULL THEN 'NO PREVIOUS DATA'
        WHEN s.Total_Runs > s.Prev_Runs 
             AND s.Total_Wickets > s.Prev_Wickets THEN 'BETTER'
        WHEN s.Total_Runs < s.Prev_Runs 
             AND s.Total_Wickets < s.Prev_Wickets THEN 'WORSE'
        ELSE 'SAME / MIXED'
    END AS Performance_Status
FROM season_compare s
JOIN Team t ON s.Team_Id = t.Team_Id
ORDER BY s.Team_Id, s.Season_Id;

#12. Can you derive more KPIs for the team strategy?
--PowerPlay
WITH powerplay_runs AS (
        SELECT
                m.Season_Id,
                b.Team_Batting,
                SUM(b.Runs_Scored) AS Total_Runs
        FROM ball_by_ball b
        JOIN matches m ON b.Match_Id = m.Match_Id
        WHERE b.Over_Id IN (1, 2, 3, 4)
        GROUP BY m.Season_Id, b.Team_Batting
)

SELECT
        t.Team_Name,
        pr.Season_Id,
        pr.Total_Runs
FROM powerplay_runs pr
JOIN team t ON pr.Team_Batting = t.Team_Id
ORDER BY pr.Season_Id;


-- Batting_performance
SELECT
        p.Player_Name,
        SUM(b.Runs_Scored) as Total_Runs,
        ROUND(SUM(b.Runs_Scored) * 100.0 / COUNT(b.Ball_Id), 2) AS Strike_Rate
FROM ball_by_ball b
JOIN player p ON b.Striker = p.Player_Id
AND Striker_Batting_Position BETWEEN 1 AND 8
GROUP BY p.Player_Name
ORDER BY Total_Runs DESC, Strike_Rate DESC, p.Player_Name
LIMIT 10;


--BoWling performance

WITH bowling_stats AS (
        SELECT
                b.Bowler,
                SUM(b.Runs_Scored) AS Runs_Conceded,
                COUNT(*) AS Balls_Bowled
        FROM ball_by_ball b
        GROUP BY b.Bowler
),
wickets_by_bowler AS (
        SELECT
                b.Bowler,
                COUNT(*) AS Wickets
        FROM ball_by_ball b
        JOIN wicket_taken w
                ON b.Match_Id = w.Match_Id
                AND b.Innings_No = w.Innings_No
                AND b.Over_Id = w.Over_Id
                AND b.Ball_Id = w.Ball_Id
        WHERE w.Player_Out IS NOT NULL
        GROUP BY b.Bowler
)

SELECT
        p.Player_Name,
        COALESCE(w.Wickets, 0) AS Wickets,
        ROUND(bs.Runs_Conceded * 6.0 / bs.Balls_Bowled, 2) AS Economy
FROM bowling_stats bs
JOIN player p ON bs.Bowler = p.Player_Id
LEFT JOIN wickets_by_bowler w ON bs.Bowler = w.Bowler
ORDER BY Wickets DESC, Economy ASC;



#13.Using SQL, write a query to find out the average wickets taken by each bowler in each venue. Also, rank the gender according to the average value.

WITH wicket_count AS (
    SELECT 
        bb.Bowler AS Bowler_Id,
        m.Venue_Id,
        COUNT(*) AS Total_Wickets
    FROM Wicket_Taken w
    JOIN Ball_by_Ball bb 
        ON w.Match_Id = bb.Match_Id
       AND w.Over_Id = bb.Over_Id
       AND w.Ball_Id = bb.Ball_Id
       AND w.Innings_No = bb.Innings_No
    JOIN Matches m 
        ON bb.Match_Id = m.Match_Id
    GROUP BY bb.Bowler, m.Venue_Id
),

bowler_matches AS (
    SELECT 
        bb.Bowler AS Bowler_Id,
        m.Venue_Id,
        COUNT(DISTINCT bb.Match_Id) AS Matches_Bowled
    FROM Ball_by_Ball bb
    JOIN Matches m 
        ON bb.Match_Id = m.Match_Id
    GROUP BY bb.Bowler, m.Venue_Id
)

SELECT
    p.Player_Id,
    p.Player_Name,
    v.Venue_Name,
    wc.Total_Wickets,
    bm.Matches_Bowled,
    ROUND(wc.Total_Wickets / NULLIF(bm.Matches_Bowled,0),2) AS Avg_Wickets_Per_Match,
    DENSE_RANK() OVER (
        PARTITION BY v.Venue_Name
        ORDER BY (wc.Total_Wickets / NULLIF(bm.Matches_Bowled,0)) DESC
    ) AS Venue_Rank
FROM wicket_count wc
JOIN bowler_matches bm 
    ON wc.Bowler_Id = bm.Bowler_Id AND wc.Venue_Id = bm.Venue_Id
JOIN Player p 
    ON wc.Bowler_Id = p.Player_Id
JOIN Venue v 
    ON wc.Venue_Id = v.Venue_Id
ORDER BY v.Venue_Name, Venue_Rank, Avg_Wickets_Per_Match DESC;

#14. Which of the given players have consistently performed well in past seasons? (will you use any visualization to solve the problem

WITH player_season_runs AS (
    SELECT 
        bb.Striker AS Player_Id,
        m.Season_Id,
        SUM(bb.Runs_Scored) AS Season_Runs
    FROM Ball_by_Ball bb
    JOIN Matches m ON bb.Match_Id = m.Match_Id
    WHERE bb.Team_Batting = 2   -- RCB Team ID = 2
    GROUP BY bb.Striker, m.Season_Id
),

player_season_wickets AS (
    SELECT
        bb.Bowler AS Player_Id,
        m.Season_Id,
        COUNT(*) AS Season_Wickets
    FROM Wicket_Taken w
    JOIN Ball_by_Ball bb 
      ON w.Match_Id = bb.Match_Id
     AND w.Over_Id = bb.Over_Id
     AND w.Ball_Id = bb.Ball_Id
     AND w.Innings_No = bb.Innings_No
    JOIN Matches m ON bb.Match_Id = m.Match_Id
    WHERE bb.Team_Bowling = 2   -- RCB bowling
    GROUP BY bb.Bowler, m.Season_Id
),

player_season_score AS (
    SELECT 
        pm.Player_Id,
        m.Season_Id,
        COALESCE(r.Season_Runs,0) AS Season_Runs,
        COALESCE(w.Season_Wickets,0) AS Season_Wickets,
        (COALESCE(r.Season_Runs,0) + 20 * COALESCE(w.Season_Wickets,0)) AS Performance_Score
    FROM Player_Match pm
    JOIN Matches m ON pm.Match_Id = m.Match_Id
    LEFT JOIN player_season_runs r 
           ON pm.Player_Id = r.Player_Id AND m.Season_Id = r.Season_Id
    LEFT JOIN player_season_wickets w 
           ON pm.Player_Id = w.Player_Id AND m.Season_Id = w.Season_Id
    WHERE pm.Team_Id = 2   -- Only RCB players
),

season_avg AS (
    SELECT 
        Season_Id,
        AVG(Performance_Score) AS Avg_Performance
    FROM player_season_score
    GROUP BY Season_Id
),

player_flags AS (
    SELECT 
        p.Player_Id,
        p.Season_Id,
        CASE 
            WHEN p.Performance_Score >= s.Avg_Performance THEN 1 
            ELSE 0 
        END AS Above_Avg_Flag
    FROM player_season_score p
    JOIN season_avg s ON p.Season_Id = s.Season_Id
),

consistent_players AS (
    SELECT 
        Player_Id,
        SUM(Above_Avg_Flag) AS Consistency_Score,
        COUNT(*) AS Seasons_Played
    FROM player_flags
    GROUP BY Player_Id
    HAVING COUNT(*) >= 2
       AND SUM(Above_Avg_Flag) / COUNT(*) >= 0.60
)

SELECT 
    pl.Player_Name,
    c.Consistency_Score
FROM consistent_players c
JOIN Player pl ON c.Player_Id = pl.Player_Id
ORDER BY c.Consistency_Score DESC;

#15. Are there players whose performance is more suited to specific venues or conditions? (how would you present this using charts?) 

WITH venue_runs AS (
    SELECT 
        bb.Striker AS Player_Id,
        m.Venue_Id,
        SUM(bb.Runs_Scored) AS Runs_Scored,
        COUNT(*) AS Balls_Faced
    FROM Ball_by_Ball bb
    JOIN Matches m ON bb.Match_Id = m.Match_Id
    GROUP BY bb.Striker, m.Venue_Id
),

venue_wickets AS (
    SELECT 
        bb.Bowler AS Player_Id,
        m.Venue_Id,
        COUNT(*) AS Wickets
    FROM Wicket_Taken w
    JOIN Ball_by_Ball bb 
      ON w.Match_Id = bb.Match_Id
     AND w.Over_Id  = bb.Over_Id
     AND w.Ball_Id  = bb.Ball_Id
     AND w.Innings_No = bb.Innings_No
    JOIN Matches m ON bb.Match_Id = m.Match_Id
    GROUP BY bb.Bowler, m.Venue_Id
)

SELECT
    p.Player_Name,
    v.Venue_Name,
    vr.Runs_Scored,
    ROUND(vr.Runs_Scored / NULLIF(vr.Balls_Faced,0), 2) AS Batting_StrikeRate,
    COALESCE(vw.Wickets,0) AS Wickets,
    CASE 
        WHEN vr.Runs_Scored >= (
            SELECT AVG(vr2.Runs_Scored)
            FROM venue_runs vr2
            WHERE vr2.Venue_Id = vr.Venue_Id
        ) OR COALESCE(vw.Wickets,0) >= (
            SELECT AVG(vw2.Wickets)
            FROM venue_wickets vw2
            WHERE vw2.Venue_Id = vr.Venue_Id
        )
        THEN 'STRONG at this Venue'
        ELSE 'Normal'
    END AS Venue_Performance_Status
FROM venue_runs vr
LEFT JOIN venue_wickets vw 
       ON vr.Player_Id = vw.Player_Id AND vr.Venue_Id = vw.Venue_Id
JOIN Player p ON p.Player_Id = vr.Player_Id
JOIN Venue v ON v.Venue_Id = vr.Venue_Id
ORDER BY p.Player_Name, v.Venue_Name;

--SUBJECTIVE QUESTIONS

1.How does the toss decision affect the result of the match? (which visualizations could be used to present your answer better) And is the impact limited to only specific venues?
SELECT 
    v.Venue_Id,
    v.Venue_Name,
    CASE 
        WHEN m.Toss_Decide = 1 THEN 'Field'
        WHEN m.Toss_Decide = 2 THEN 'Bat'
        ELSE 'Unknown'
    END AS Toss_Decide,
    
    SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) AS Toss_Winner_Wins,
    SUM(CASE WHEN m.Toss_Winner != m.Match_Winner THEN 1 ELSE 0 END) AS Toss_Winner_Losses,
    COUNT(m.Match_Id) AS Total_Matches,

    ROUND(
       (SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) 
        / COUNT(m.Match_Id)) * 100, 2
    ) AS Win_Percentage

FROM Matches m
JOIN Venue v 
    ON m.Venue_Id = v.Venue_Id
WHERE m.Match_Winner IS NOT NULL

GROUP BY 
    v.Venue_Id, v.Venue_Name, m.Toss_Decide
ORDER BY 
    v.Venue_Id ASC,   -- ✅ Venue Id in ascending order
    m.Toss_Decide;

SELECT 
    v.Venue_Id,
    v.Venue_Name,
    CASE 
        WHEN m.Toss_Decide = 1 THEN 'Field'
        WHEN m.Toss_Decide = 2 THEN 'Bat'
        ELSE 'Unknown'
    END AS Toss_Decide,
    
    SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) AS Toss_Winner_Wins,
    SUM(CASE WHEN m.Toss_Winner != m.Match_Winner THEN 1 ELSE 0 END) AS Toss_Winner_Losses,
    COUNT(m.Match_Id) AS Total_Matches,

    ROUND(
       (SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) 
        / COUNT(m.Match_Id)) * 100, 2
    ) AS Win_Percentage

FROM Matches m
JOIN Venue v 
    ON m.Venue_Id = v.Venue_Id
WHERE m.Match_Winner IS NOT NULL

GROUP BY 
    v.Venue_Id, v.Venue_Name, m.Toss_Decide
ORDER BY 
    v.Venue_Id ASC,   -- ✅ Venue ID descending
    m.Toss_Decide;

2.Suggest some of the players who would be best fit for the team.

WITH player_season_runs AS (
    SELECT 
        bb.Striker AS Player_Id,
        m.Season_Id,
        SUM(bb.Runs_Scored) AS Season_Runs
    FROM Ball_by_Ball bb
    JOIN Matches m ON bb.Match_Id = m.Match_Id
    GROUP BY bb.Striker, m.Season_Id
),

player_season_wickets AS (
    SELECT
        bb.Bowler AS Player_Id,
        m.Season_Id,
        COUNT(*) AS Season_Wickets
    FROM Wicket_Taken w
    JOIN Ball_by_Ball bb 
      ON w.Match_Id = bb.Match_Id
     AND w.Over_Id = bb.Over_Id
     AND w.Ball_Id = bb.Ball_Id
     AND w.Innings_No = bb.Innings_No
    JOIN Matches m ON bb.Match_Id = m.Match_Id
    GROUP BY bb.Bowler, m.Season_Id
),

player_season_score AS (
    SELECT 
        pm.Player_Id,
        m.Season_Id,
        COALESCE(r.Season_Runs,0) AS Season_Runs,
        COALESCE(w.Season_Wickets,0) AS Season_Wickets,
        (COALESCE(r.Season_Runs,0) + 20 * COALESCE(w.Season_Wickets,0)) AS Performance_Score
    FROM Player_Match pm
    JOIN Matches m ON pm.Match_Id = m.Match_Id
    LEFT JOIN player_season_runs r 
           ON pm.Player_Id = r.Player_Id AND m.Season_Id = r.Season_Id
    LEFT JOIN player_season_wickets w 
           ON pm.Player_Id = w.Player_Id AND m.Season_Id = w.Season_Id
    GROUP BY pm.Player_Id, m.Season_Id
),

season_avg AS (
    SELECT 
        Season_Id,
        AVG(Performance_Score) AS Avg_Performance
    FROM player_season_score
    GROUP BY Season_Id
),

player_flags AS (
    SELECT 
        p.Player_Id,
        p.Season_Id,
        CASE 
            WHEN p.Performance_Score >= s.Avg_Performance THEN 1 
            ELSE 0 
        END AS Above_Avg_Flag
    FROM player_season_score p
    JOIN season_avg s ON p.Season_Id = s.Season_Id
)

SELECT 
    pl.Player_Name
FROM player_flags f
JOIN Player pl ON f.Player_Id = pl.Player_Id
GROUP BY pl.Player_Id, pl.Player_Name
HAVING COUNT(*) >= 2        -- played at least 2 seasons
   AND SUM(Above_Avg_Flag) / COUNT(*) >= 0.60   -- 60% threshold for consistency
ORDER BY pl.Player_Name;

4.Which players offer versatility in their skills and can contribute effectively with both bat and ball? (can you visualize the data for the same)

WITH batting AS (
    SELECT 
        bb.Striker AS Player_Id,
        SUM(bb.Runs_Scored) AS Runs
    FROM Ball_by_Ball bb
    GROUP BY bb.Striker
),

bowling AS (
    SELECT
        w.Player_out AS Player_Id,
        COUNT(*) AS Wickets
    FROM Wicket_Taken w
    GROUP BY w.Player_out
)

SELECT
    p.Player_Name AS All_Rounders,
    COALESCE(b.Runs,0) AS Runs,
    COALESCE(w.Wickets,0) AS Wickets
FROM Player p
LEFT JOIN batting b ON p.Player_Id = b.Player_Id
LEFT JOIN bowling w ON p.Player_Id = w.Player_Id
WHERE COALESCE(b.Runs,0) > 200   -- threshold to filter true all-rounders
  AND COALESCE(w.Wickets,0) > 10
ORDER BY Runs DESC;

WITH batting AS (
    SELECT 
        bb.Striker AS Player_Id,
        SUM(bb.Runs_Scored) AS Total_Runs
    FROM Ball_by_Ball bb
    GROUP BY bb.Striker
),

bowling AS (
    SELECT
        w.Player_out AS Player_Id,
        COUNT(*) AS Total_Wickets
    FROM Wicket_Taken w
    GROUP BY w.Player_out
),

allrounder AS (
    SELECT 
        p.Player_Id,
        p.Player_Name,
        COALESCE(b.Total_Runs,0) AS Total_Runs,
        COALESCE(w.Total_Wickets,0) AS Total_Wickets,
        (COALESCE(b.Total_Runs,0) + 20 * COALESCE(w.Total_Wickets,0)) AS Allrounder_Score
    FROM Player p
    LEFT JOIN batting b ON p.Player_Id = b.Player_Id
    LEFT JOIN bowling w ON p.Player_Id = w.Player_Id
)

SELECT *
FROM allrounder
WHERE Total_Runs > 200  -- softer filter
  AND Total_Wickets > 3  -- softer filter
ORDER BY Allrounder_Score DESC;

5.Are there players whose presence positively influences the morale and performance of the team? (justify your answer using visualization)

WITH player_team AS (
    SELECT 
        pm.Player_Id,
        tm.Team_Name,
        tm.Team_Id
    FROM Player_Match pm
    JOIN Team tm ON pm.Team_Id = tm.Team_Id
    GROUP BY pm.Player_Id, tm.Team_Id
),

player_impact AS (
    SELECT 
        pt.Player_Id,
        pt.Team_Name,
        SUM(CASE WHEN m.Match_Winner = pt.Team_Id THEN 1 ELSE 0 END) AS Wins_With_Player,
        COUNT(*) AS Matches_With_Player,
        ROUND(
            100 * SUM(CASE WHEN m.Match_Winner = pt.Team_Id THEN 1 ELSE 0 END) 
            / COUNT(*), 2
        ) AS Win_Percentage_With_Player
    FROM Player_Match pm
    JOIN player_team pt ON pm.Player_Id = pt.Player_Id 
    JOIN Matches m ON pm.Match_Id = m.Match_Id
    GROUP BY pt.Player_Id, pt.Team_Name
    HAVING COUNT(*) >= 20 -- played enough matches to matter
)

SELECT 
    p.Player_Id,
    p.Player_Name AS Valuable_player,
    i.Team_Name
FROM player_impact i
JOIN Player p ON i.Player_Id = p.Player_Id
ORDER BY i.Win_Percentage_With_Player DESC
LIMIT 5;

7.What do you think could be the factors contributing to the high-scoring matches and the impact on viewership and team strategies
WITH match_runs AS (
    SELECT 
        Match_Id,
        SUM(Runs_Scored) AS Total_Runs
    FROM ball_by_ball
    GROUP BY Match_Id
)

SELECT
    v.Venue_Name,
    ROUND(AVG(mr.Total_Runs),0) AS Avg_Runs_Per_Match,
    COUNT(m.Match_Id) AS Total_Matches
FROM venue v
JOIN matches m ON v.Venue_Id = m.Venue_Id
JOIN match_runs mr ON m.Match_Id = mr.Match_Id
GROUP BY v.Venue_Name
HAVING COUNT(m.Match_Id) >= 5
ORDER BY Avg_Runs_Per_Match DESC, Total_Matches DESC;

8.Analyze the impact of home-ground advantage on team performance and identify strategies to maximize this advantage for RCB.

WITH match_runs AS (
    SELECT 
        Match_Id,
        SUM(Runs_Scored) AS Total_Runs
    FROM ball_by_ball
    GROUP BY Match_Id
)

SELECT
    v.Venue_Name,
    ROUND(AVG(mr.Total_Runs),0) AS Avg_Runs_Per_Match,
    COUNT(m.Match_Id) AS Total_Matches
FROM venue v
JOIN matches m ON v.Venue_Id = m.Venue_Id
JOIN match_runs mr ON m.Match_Id = mr.Match_Id
WHERE v.Venue_Name = 'M Chinnaswamy Stadium'   
  AND (m.Team_1 = 2 OR m.Team_2 = 2)          
GROUP BY v.Venue_Name;

9.Come up with a visual and analytical analysis of the RCB's past season's performance and potential reasons for them not winning a trophy.
--Season-wise Wins, Losses & Win % (RCB = Team_Id = 2)
WITH rcb AS (
    SELECT Season_Id, Match_Winner
    FROM matches
    WHERE Team_1 = 2 OR Team_2 = 2
)
SELECT
    Season_Id,
    COUNT(*) AS Matches_Played,
    SUM(CASE WHEN Match_Winner = 2 THEN 1 ELSE 0 END) AS Wins,
    SUM(CASE WHEN Match_Winner <> 2 AND Match_Winner IS NOT NULL THEN 1 ELSE 0 END) AS Losses,
    ROUND((SUM(CASE WHEN Match_Winner = 2 THEN 1 ELSE 0 END) / COUNT(*)) * 100, 2) AS Win_Percentage
FROM rcb
GROUP BY Season_Id
ORDER BY Season_Id;

--Powerplay Runs (Overs 1–6)
WITH pp AS (
    SELECT m.Season_Id, b.Team_Batting, SUM(b.Runs_Scored) AS PP_Runs
    FROM ball_by_ball b
    JOIN matches m ON b.Match_Id = m.Match_Id
    WHERE b.Over_Id BETWEEN 1 AND 6
    GROUP BY m.Season_Id, b.Team_Batting
)
SELECT Season_Id, PP_Runs
FROM pp
WHERE Team_Batting = 2
ORDER BY Season_Id;

--RCB Bowling — Wickets & Economy

WITH bowl AS (
    SELECT
        b.Bowler,
        SUM(COALESCE(b.Runs_Scored,0)) AS Runs_Conceded,
        COUNT(*) AS Balls_Bowled
    FROM ball_by_ball b
    WHERE b.Team_Bowling = 2
    GROUP BY b.Bowler
),
wickets_by_bowler AS (
    SELECT
        b.Bowler,
        COUNT(*) AS Wickets
    FROM ball_by_ball b
    JOIN wicket_taken w
      ON b.Match_Id = w.Match_Id
     AND b.Innings_No = w.Innings_No
     AND b.Over_Id = w.Over_Id
     AND b.Ball_Id = w.Ball_Id
    WHERE w.Player_Out IS NOT NULL
      AND b.Team_Bowling = 2
    GROUP BY b.Bowler
)
SELECT
    p.Player_Name,
    COALESCE(wb.Wickets, 0) AS Wickets,
    ROUND( (bo.Runs_Conceded * 6.0) / NULLIF(bo.Balls_Bowled,0), 2) AS Economy
FROM bowl bo
JOIN player p ON bo.Bowler = p.Player_Id
LEFT JOIN wickets_by_bowler wb ON bo.Bowler = wb.Bowler
ORDER BY Wickets DESC, Economy ASC;

--Death-Over (16–20) Economy 
SELECT p.Player_Name,
       SUM(b.Runs_Scored) AS Runs_Conceded,
       COUNT(*) AS Balls,
       ROUND((SUM(b.Runs_Scored) * 6) / COUNT(*),2) AS Death_Economy
FROM ball_by_ball b
JOIN player p ON b.Bowler = p.Player_Id
WHERE b.Team_Bowling = 2 AND b.Over_Id BETWEEN 16 AND 20
GROUP BY p.Player_Name
ORDER BY Death_Economy DESC;

--Top Batsmen for RCB 

SELECT p.Player_Name,
       SUM(b.Runs_Scored) AS Total_Runs
FROM ball_by_ball b
JOIN player p ON b.Striker = p.Player_Id
WHERE b.Team_Batting = 2
GROUP BY p.Player_Name
ORDER BY Total_Runs DESC
LIMIT 10;

11.In the "Match" table, some entries in the "Opponent_Team" column are incorrectly spelled as "Delhi_Capitals" instead of "Delhi_Daredevils". Write an SQL query to replace all occurrences of "Delhi_Capitals" with "Delhi_Daredevils".

SET SQL_SAFE_UPDATES = 0;

UPDATE team
SET Team_Name = 'Delhi Daredevils'
WHERE Team_Name = 'Delhi Capitals';

SET SQL_SAFE_UPDATES = 1;




