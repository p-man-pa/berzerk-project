unit bz_robot_render;

interface

procedure robot_render();

implementation

uses
    bz_globals;

{------------------------------------------------------------------------------
    robot_render

    Renders all queued full robot XOR operations.

    All screen and sprite address calculations have already been performed
    by robot_pre_render(). Each queue entry represents one complete
    11-scanline XOR operation.
------------------------------------------------------------------------------}
procedure robot_render();
var
    q, line: byte;
    screenPtr : PByte register;
    spritePtr : PByte register;
begin
    
    { FULL ROBOT RENDER QUEUE }
    if robotFullRenderCount > 0 then
    begin
        for q := 0 to (robotFullRenderCount - 1) do
        begin 
            // Pull pre-calculated pointers
            screenPtr := robotFullRenderScreenPtr[q];
            spritePtr := robotFullRenderSpritePtr[q];

            if robotFullRenderExplosion[q] then
            begin

                asm {
                    ldx #16

                explode_draw_line:
                    ldy #0

                    lda (screenPtr),y
                    eor (spritePtr),y
                    sta (screenPtr),y

                    iny
                    lda (screenPtr),y
                    eor (spritePtr),y
                    sta (screenPtr),y

                    iny
                    lda (screenPtr),y
                    eor (spritePtr),y
                    sta (screenPtr),y

                    iny
                    lda (screenPtr),y
                    eor (spritePtr),y
                    sta (screenPtr),y

                    iny
                    lda (screenPtr),y
                    eor (spritePtr),y
                    sta (screenPtr),y

                    clc
                    lda spritePtr
                    adc #5
                    sta spritePtr
                    bcc explode_sprite_ok
                    inc spritePtr+1

                explode_sprite_ok:
                    clc
                    lda screenPtr
                    adc #40
                    sta screenPtr
                    bcc explode_screen_ok
                    inc screenPtr+1

                explode_screen_ok:
                    dex
                    bne explode_draw_line
                };

            end
            else
            begin

                asm {
                    ldx #11

                draw_line:
                    ldy #0

                    lda (screenPtr),y
                    eor (spritePtr),y
                    sta (screenPtr),y

                    iny
                    lda (screenPtr),y
                    eor (spritePtr),y
                    sta (screenPtr),y

                    iny
                    lda (screenPtr),y
                    eor (spritePtr),y
                    sta (screenPtr),y

                    clc
                    lda spritePtr
                    adc #3
                    sta spritePtr
                    bcc sprite_ok
                    inc spritePtr+1
                sprite_ok:
                    clc
                    lda screenPtr
                    adc #40
                    sta screenPtr
                    bcc screen_ok
                    inc screenPtr+1
                screen_ok:

                    dex
                    bne draw_line

                };
            end;
        end;

    end;

    { -------------------------------------------------------------------------
      EYE-ONLY RENDER QUEUE
      Pointers already reference the second scanline, so there are no
      address calculations or pointer advances here.
      ------------------------------------------------------------------------- }
    if robotEyeRenderCount > 0 then
    begin
        for q := 0 to (robotEyeRenderCount - 1) do
        begin
            // Pull pre-calculated eye pointers
            screenPtr := robotEyeRenderScreenPtr[q];
            spritePtr := robotEyeRenderSpritePtr[q];

            asm {
                ldy #0

                lda (screenPtr),y
                eor (spritePtr),y
                sta (screenPtr),y

                iny
                lda (screenPtr),y
                eor (spritePtr),y
                sta (screenPtr),y

                iny
                lda (screenPtr),y
                eor (spritePtr),y
                sta (screenPtr),y
            };
        end;
    end;
    
end;

end.