{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_scoring.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Tracks the player's score and draws the heads-up display (HUD).

    Responsibilities:
        - Add points and maintain the high score.
        - Award maze points and animate the one-time starting level bonus.
        - Draw the score, bonus and remaining lives.

    Dependencies:
        atari, bz_audio, bz_globals

    Notes:
        The HUD uses two rows of 40 characters. Each lower character
        sits 40 bytes after its upper half in hud_buffer.
==============================================================================}

unit bz_scoring;

interface

// ============================================================================
// PUBLIC SCORING API
// ============================================================================

procedure hud_update;
procedure player_add_score(points: word);
procedure player_award_bonus;

implementation

uses
    atari,
    bz_audio,
    bz_globals;

// ============================================================================
// SECTION 1 - HUD DRAWING
// ============================================================================

{------------------------------------------------------------------------------
    hud_draw_number

    Right-align a decimal value between columns left and x, inclusive.
    Draw at least one digit for zero. If the number exceeds the field,
    keep the rightmost digits and leave neighboring fields untouched.
------------------------------------------------------------------------------}
procedure hud_draw_number(value: cardinal; left, x: byte);
const
    // Decimal places avoid two 32-bit divisions per digit on the 6502.
    Places: array[0..9] of cardinal = (
        1, 10, 100, 1000, 10000, 100000, 1000000, 10000000, 100000000, 1000000000
    );
var
    place: cardinal;
    digit, pos: byte;
    leading: boolean;
begin
    // Skip unused high places. Only scores beyond the HUD width need
    // extra subtractions to discard digits to the left of the field.
    pos := x - left;
    if value >= Places[pos + 1] then pos := High(Places);
    leading := true;
    repeat
        place := Places[pos];
        digit := 0;
        while value >= place do
        begin
            value := value - place;
            Inc(digit);
        end;

        if pos <= x - left then
        begin
            if (digit <> 0) or (pos = 0) then leading := false;
            if leading then
            begin
                hud_buffer[left] := 0;
                hud_buffer[left + 40] := 0;
            end
            else
            begin
                // Codes 1-10 hold the upper halves and 11-20 the lower.
                hud_buffer[left] := digit + 1;
                hud_buffer[left + 40] := digit + 11;
            end;
            Inc(left);
        end;
        if pos = 0 then Exit;
        Dec(pos);
    until false;
end;

{------------------------------------------------------------------------------
    hud_draw_bonus_label

    Draw BONUS in columns 18-22. The custom font stores the five upper
    halves together, followed by the five lower halves.
------------------------------------------------------------------------------}
procedure hud_draw_bonus_label;
const
    BONUS_X = 18;
var
    i: byte;
begin
    for i := 0 to 4 do begin
        hud_buffer[BONUS_X + i]      := 41 + i;
        hud_buffer[BONUS_X + i + 40] := 46 + i;
    end;
end;

{------------------------------------------------------------------------------
    hud_draw_lives

    Draw up to five life icons starting at column 8. Each icon occupies
    two columns in both HUD rows.
------------------------------------------------------------------------------}
procedure hud_draw_lives(lives: byte);
const
    MAX_DISPLAY_LIVES = 5;
var
    i, x: byte;
begin
    x := 8;

    for i := 0 to MAX_DISPLAY_LIVES - 1 do
    begin
        if i < lives then
        begin
            hud_buffer[x]      := $33;
            hud_buffer[x + 1]  := $34;
            hud_buffer[x + 40] := $39;
            hud_buffer[x + 41] := $3A;
        end
        else
        begin
            // Clear all four characters when a life is lost.
            hud_buffer[x]      := 0;
            hud_buffer[x + 1]  := 0;
            hud_buffer[x + 40] := 0;
            hud_buffer[x + 41] := 0;
        end;

        Inc(x, 2);
    end;
end;

{------------------------------------------------------------------------------
    hud_update_score

    Refresh only the numeric fields. The score occupies columns 0-6
    and the bonus occupies columns 24-28.
------------------------------------------------------------------------------}
procedure hud_update_score;
begin
    hud_draw_number(Player.score, 0, 6);
    hud_draw_number(Player.bonus, 24, 28);
end;

// ============================================================================
// SECTION 2 - ROUND AND SCORE UPDATES
// ============================================================================

{------------------------------------------------------------------------------
    hud_update

    Redraw the entire HUD at the start of a round, including the static
    label and the player's remaining lives.
------------------------------------------------------------------------------}
procedure hud_update;
begin
    hud_draw_bonus_label();
    hud_update_score();
    hud_draw_lives(Player.lives);
end;

{------------------------------------------------------------------------------
    player_add_score

    Each threshold pays once, even when one award crosses both. The
    starting level affects difficulty but never changes these thresholds.
    robot_destroy sets the normal bonus on the last kill. Updating the
    score must leave the remaining bonus untouched during the countdown.
------------------------------------------------------------------------------}
procedure player_add_score(points: word);
const
    FIRST_EXTRA_LIFE  = 5000;
    SECOND_EXTRA_LIFE = 10000;
var
    oldScore: cardinal;
begin
    oldScore := Player.score;
    Player.score := oldScore + points;

    if oldScore < SECOND_EXTRA_LIFE then
    begin
        if (oldScore < FIRST_EXTRA_LIFE) and (Player.score >= FIRST_EXTRA_LIFE) then
        begin
            Inc(Player.lives);
            hud_draw_lives(Player.lives);
            audio_play_sound(SND_EXTRA_LIFE);
        end;
        if Player.score >= SECOND_EXTRA_LIFE then
        begin
            Inc(Player.lives);
            hud_draw_lives(Player.lives);
            audio_play_sound(SND_EXTRA_LIFE);
        end;
    end;

    if Player.score > GameHighScore then
        GameHighScore := Player.score;

    hud_update_score();
end;

{------------------------------------------------------------------------------
    player_award_bonus

    Called only on escape, with sprites cleared and gameplay audio stopped.
    The first exit consumes the opportunity, even if robots remain. A death
    before that exit leaves the player eligible to retry.
------------------------------------------------------------------------------}
procedure player_award_bonus;
const
    // Ten rising ticks, then a three-note finish. Lower divisors raise pitch.
    Notes: array[0..9] of byte = (121, 107, 96, 90, 80, 71, 63, 60, 53, 47);
    Walls: array[0..4] of byte = (COLOR_CYAN, COLOR_GREEN, COLOR_YELLOW,
                                 COLOR_ORANGE, COLOR_WHITE);
var
    step: word;
    i, col, beat, oldWall, oldInk: byte;
begin
    player_add_score(Player.bonus);
    if not Player.firstMaze then Exit;
    Player.firstMaze := false;
    if (Player.levelOffset = 0) or (RobotKillCount <> RobotCount) then Exit;

    // The transfer replaces the virtual difficulty offset with real points.
    Player.bonus := Player.levelOffset;
    Player.levelOffset := 0;
    step := Player.bonus div 10;
    oldWall := color2;
    oldInk := color3;
    if palnts = 0 then beat := 6 else beat := 5;

    // Mode 4 high-bit digits use COLPF3. Highlight only the bonus field.
    hud_draw_number(Player.bonus, 24, 28);
    for col := 24 to 28 do
    begin
        hud_buffer[col] := hud_buffer[col] or $80;
        hud_buffer[col + 40] := hud_buffer[col + 40] or $80;
    end;
    color3 := COLOR_WHITE;
    audio_bonus_tone(144, beat);
    color3 := COLOR_YELLOW;
    Pause(beat);

    for i := 0 to High(Notes) do
    begin
        // Transfer the remainder on the final tick if thresholds change.
        if i = High(Notes) then step := Player.bonus;
        Dec(Player.bonus, step);
        player_add_score(step);
        color2 := Walls[i shr 1];
        audio_bonus_tone(Notes[i], 2);
        Pause(beat - 2);
    end;

    audio_bonus_tone(60, beat);
    audio_bonus_tone(47, beat);
    audio_bonus_tone(40, beat);
    color3 := oldInk;
    color2 := oldWall;
end;
end.
