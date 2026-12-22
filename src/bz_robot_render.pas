{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_robot_render.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Draws the XOR operations queued by robot_pre_render in bz_robot.

    Responsibilities:
        - Erase and draw full robots and explosions in queue order.
        - Update only the eye scanline when a standing robot looks around.

    Dependencies:
        bz_globals supplies the render queues and sprite dimensions.

    Notes:
        The main loop waits for RobotRenderReady before calling robot_render.
        Keep the byte operations unrolled to limit work in the drawing window.
        If sprite widths change, update the unrolled operations as well.
==============================================================================}
unit bz_robot_render;

interface

procedure robot_render();

implementation

uses
    bz_globals;

{------------------------------------------------------------------------------
    robot_render

    Process full sprites first, then eye updates. XORing the same sprite
    at the same address a second time restores the underlying pixels.

    For full sprites, X counts remaining scanlines and Y indexes all bytes
    from a fixed sprite address. Y also offsets the screen address, so each
    row advances screenPtr by the screen stride minus the sprite row width.
    The entire sprite must fit within the 8-bit Y index.
------------------------------------------------------------------------------}
procedure robot_render();
var
    q         : byte;
    screenPtr : PByte register;
    spritePtr : PByte register;
begin
    // Full sprites. Check the count before entering each repeat loop.
    if robotFullRenderCount > 0 then
    begin
        q := 0;
        repeat
            screenPtr := robotFullRenderScreenPtr[q];
            spritePtr := robotFullRenderSpritePtr[q];

            if robotFullRenderExplosion[q] then
            begin

                // Explosion frames occupy five bytes per scanline.
                asm {
                    ldx #bz_globals.ROBOT_EXPLOSION_HEIGHT
                    ldy #0

                explode_draw_line:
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

                    iny

                    ; Account for the five bytes already advanced by Y.
                    clc
                    lda screenPtr
                    adc #(bz_globals.SCREEN_BYTES_X-bz_globals.ROBOT_EXPLOSION_BYTES)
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

                // Robot frames occupy three bytes per scanline.
                asm {
                    ldx #bz_globals.ROBOT_HEIGHT
                    ldy #0

                draw_line:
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

                    ; Account for the three bytes already advanced by Y.
                    clc
                    lda screenPtr
                    adc #(bz_globals.SCREEN_BYTES_X-bz_globals.ROBOT_BYTES)
                    sta screenPtr
                    bcc screen_ok
                    inc screenPtr+1
                screen_ok:

                    dex
                    bne draw_line

                };
            end;

            Inc(q);
        until q = robotFullRenderCount;
    end;

    // Eye updates. Both pointers already address the second scanline.
    if robotEyeRenderCount > 0 then
    begin
        q := 0;
        repeat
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

            Inc(q);
        until q = robotEyeRenderCount;
    end;
    
end;

end.
