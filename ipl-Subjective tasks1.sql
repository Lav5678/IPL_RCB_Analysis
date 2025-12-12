

Use ipl;
Show tables;

#1.How does the toss decision affect the result of the match? (which visualizations could be used to present your answer better) And is the impact limited to only specific venues?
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
    v.Venue_Id ASC,  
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
    v.Venue_Id ASC,   
    m.Toss_Decide;

#2.Suggest some of the players who would be best fit for the team.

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

#3.What are some of the parameters that should be focused on while selecting the players?

WITH Batting AS (
    SELECT
        Striker AS Player_Id,
        SUM(Runs_Scored) AS Total_Runs,
        COUNT(*) AS Balls_Faced,
        -- Corrected for floating-point division: (Runs / Balls) * 100
        ROUND(SUM(Runs_Scored) * 1.0 / COUNT(*) * 100, 2) AS Strike_Rate
    FROM Ball_by_Ball
    GROUP BY Striker
),

Bowling AS (
    SELECT
        Bowler AS Player_Id,
        COUNT(*) AS Balls_Bowled,
        SUM(Runs_Scored) AS Runs_Conceded,
        -- Corrected for floating-point division: (Runs * 6 / Balls)
        ROUND(SUM(Runs_Scored) * 6.0 / COUNT(*), 2) AS Economy_Rate
    FROM Ball_by_Ball
    GROUP BY Bowler
),

Wickets AS (
    SELECT
        b.Bowler AS Player_Id,
        COUNT(*) AS Wickets_Taken
    FROM Ball_by_Ball b
    JOIN Wicket_Taken w
        ON b.Match_Id = w.Match_Id
        AND b.Over_Id = w.Over_Id
        AND b.Ball_Id = w.Ball_Id
        AND b.Innings_No = w.Innings_No
    GROUP BY b.Bowler
)

SELECT 
    p.Player_Name,
    COALESCE(b.Total_Runs, 0) AS Total_Runs,
    COALESCE(b.Strike_Rate, 0) AS Strike_Rate,
    COALESCE(bl.Economy_Rate, 0) AS Economy_Rate,
    COALESCE(w.Wickets_Taken, 0) AS Wickets_Taken
FROM Player p
LEFT JOIN Batting b ON p.Player_Id = b.Player_Id
LEFT JOIN Bowling bl ON p.Player_Id = bl.Player_Id
LEFT JOIN Wickets w ON p.Player_Id = w.Player_Id
ORDER BY p.Player_Name;


#4.Which players offer versatility in their skills and can contribute effectively with both bat and ball? (can you visualize the data for the same)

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
  AND Total_Wickets > 3  
ORDER BY Allrounder_Score DESC;

#5.Are there players whose presence positively influences the morale and performance of the team? (justify your answer using visualization)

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
    HAVING COUNT(*) >= 20 
)

SELECT 
    p.Player_Id,
    p.Player_Name AS Valuable_player,
    i.Team_Name
FROM player_impact i
JOIN Player p ON i.Player_Id = p.Player_Id
ORDER BY i.Win_Percentage_With_Player DESC
LIMIT 5;

#7.What do you think could be the factors contributing to the high-scoring matches and the impact on viewership and team strategies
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

#8.Analyze the impact of home-ground advantage on team performance and identify strategies to maximize this advantage for RCB.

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

#9.Come up with a visual and analytical analysis of the RCB's past season's performance and potential reasons for them not winning a trophy.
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

#11.In the "Match" table, some entries in the "Opponent_Team" column are incorrectly spelled as "Delhi_Capitals" instead of "Delhi_Daredevils". Write an SQL query to replace all occurrences of "Delhi_Capitals" with "Delhi_Daredevils".

SET SQL_SAFE_UPDATES = 0;

UPDATE team
SET Team_Name = 'Delhi Daredevils'
WHERE Team_Name = 'Delhi Capitals';

SET SQL_SAFE_UPDATES = 1;




