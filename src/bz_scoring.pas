unit bz_scoring;

interface

procedure hud_update(score:PWord; lives:PByte; level:PByte; bonus:PWord);
procedure player_add_score(points: word);

implementation

uses
    bz_globals;

{------------------------------------------------------------------------------
    player_add_score

    Adds points to the player's score, updates the high score, and refreshes 
    the score display.
------------------------------------------------------------------------------}
procedure player_add_score(points: word);
begin

    // Update player score
    Player.score := Player.score + points;

    // Award maze completion bonus
    if (RobotCount > 0) and (RobotKillCount = RobotCount) then
        Player.bonus := word(RobotCount) * ROBOT_BONUS_POINTS;

    // Update high score if necessary
    if Player.score > GameHighScore then
        GameHighScore := Player.score;

    // Update the HUD
    hud_update(@Player.score, nil, nil, @Player.bonus);

end;


{------------------------------------------------------------------------------
    hud_draw_score

    Draws the score right-justified to the left of the life icons.
------------------------------------------------------------------------------}
procedure hud_draw_score(score: word);

var
    digit, x: byte;

begin

    // Clear score area (columns 0-6)
    for x := 0 to 6 do begin
        hud_buffer[x]      := 0;
        hud_buffer[x + 40] := 0;
    end;

    // Start at rightmost score column
    x := 6;

    repeat

        digit := score mod 10;
        score := score div 10;

        // Draw digit (top and bottom halves)
        hud_buffer[x]      := digit + 1;
        hud_buffer[x + 40] := digit + 11;

        Dec(x);

    until (score = 0) or (x = 255);

end;

{------------------------------------------------------------------------------
    hud_draw_bonus

    Draws BONUS and its value to the HUD.
    BONUS starts at column 18.
    The value starts at column 24.
    Leading zeros are suppressed.
------------------------------------------------------------------------------}
procedure hud_draw_bonus(bonus: word);

const
    BONUS_X = 18;
    VALUE_X = 24;
    VALUE_WIDTH = 5;

var
    i, digit, x: byte;

begin

    // Draw BONUS label
    for i := 0 to 4 do begin
        hud_buffer[BONUS_X + i]      := 41 + i;
        hud_buffer[BONUS_X + i + 40] := 46 + i;
    end;

    // Clear bonus value area
    for i := 0 to VALUE_WIDTH - 1 do begin
        hud_buffer[VALUE_X + i]      := 0;
        hud_buffer[VALUE_X + i + 40] := 0;
    end;

    // Right-justify bonus value
    x := VALUE_X + VALUE_WIDTH - 1;

    repeat

        digit := bonus mod 10;
        bonus := bonus div 10;

        hud_buffer[x]      := digit + 1;
        hud_buffer[x + 40] := digit + 11;

        if x = VALUE_X then Break;

        Dec(x);

    until bonus = 0;

end;

{------------------------------------------------------------------------------
    hud_draw_level

    Displays the current game level as a two-digit number directly below the 
    player's lives on the second HUD row.
------------------------------------------------------------------------------}
procedure hud_draw_level(level: byte);
begin

    // LEVEL LABEL
    hud_buffer[70] := $2C;  // L
    hud_buffer[71] := $25;  // E
    hud_buffer[72] := $36;  // V
    hud_buffer[73] := $25;  // E
    hud_buffer[74] := $2C;  // L
    hud_buffer[75] := $00;  // Space

    hud_buffer[76] := $10 + (level div 10);
    hud_buffer[77] := $10 + (level mod 10);

end;

{------------------------------------------------------------------------------
    hud_draw_lives

    Draws up to MAX_DISPLAY_LIVES to the HUD.
------------------------------------------------------------------------------}
procedure hud_draw_lives(lives: byte);
const
    MAX_DISPLAY_LIVES = 5;
var
    i, x: byte;
begin

    // Clear life display
    for i := 0 to 9 do begin
        hud_buffer[8 + i]  := 0;
        hud_buffer[48 + i] := 0;
    end;

    // Limit the number of displayed lives
    if lives > MAX_DISPLAY_LIVES then
        lives := MAX_DISPLAY_LIVES;

    // Nothing to draw
    if lives = 0 then Exit;

    // Draw each life
    for i := 0 to lives - 1 do begin

        x := 8 + (i * 2);

        hud_buffer[x]      := $33;
        hud_buffer[x + 1]  := $34;

        hud_buffer[x + 40]     := $39;
        hud_buffer[x + 41]     := $3A;

    end;

end; 

{------------------------------------------------------------------------------
    hud_update

    Updates the hud with the specified values.
------------------------------------------------------------------------------}
procedure hud_update(score:PWord; lives:PByte; level:PByte; bonus:PWord);
begin
    if score <> nil then hud_draw_score(score^);
    if lives <> nil then hud_draw_lives(lives^);
    if bonus <> nil then hud_draw_bonus(bonus^);
//    if level <> nil then hud_draw_level(level^);
end;



end.