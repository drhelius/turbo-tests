SHOW_ALIGNMENT	= 1

ROM_ID		= $40
	.include "suite.asm"

rom_title:
	db "GEOMETRY", 0

rom_tests:
	TEST "DISPLAY WIDTH", test_width
	TEST "DISPLAY START", test_start
	TEST "TWO ROWS", test_two
	TEST "THREE ROWS", test_three
	TEST "CUT DISPLAY", test_cut
	TEST "MISSING ROW", test_missing
	TEST "HDS LIMIT", test_hds
	TEST "HDW LIMIT", test_hdw
	TEST "HDE LIMIT", test_hde
	TEST "HSW LIMIT", test_hsw
	TEST "LATCHES 352", test_352
	TEST "LATCHES 512", test_512
	TEST "VSW LIMIT", test_vsw
	TEST "VDS LIMIT", test_vds
	TEST "VDR LIMIT", test_vdr
	TEST "VCR LIMIT", test_vcr
	TEST "HEIGHT", test_height
	TEST "TOO HIGH", test_high
	TEST "CUT LAST ROWS", test_last
	TEST "CUT FIRST ROWS", test_first_rows
	TESTS_END

ROW		= 100
NORMAL_HSR	= $0202
NORMAL_HDR	= $031F

test_width:
	TIME .same, ROW, 200, 20
	CHECK_CYCLES 910
	TIME .narrow, ROW, 200, 420
	CHECK_CYCLES 878
	TIME .wide, ROW, 200, 420
	CHECK_CYCLES 942
	rts
.same:
	RASTER ROW + 2
	jmp STREAM
.narrow:
	VDC R_HDR, $031C
	bra restore_width
.wide:
	VDC R_HDR, $0322
	jmp restore_width

restore_width:
	DELAY 366
	VDC R_HDR, NORMAL_HDR
	RASTER ROW + 2
	jmp STREAM

test_start:
	TIME .left, ROW, 200, 420
	CHECK_RANGE 888, 889
	TIME .right, ROW, 200, 420
	CHECK_CYCLES 942
	rts
.left:
	VDC R_HSR, $0002
	bra .restore
.right:
	VDC R_HSR, $0502
	jmp .restore
.restore:
	DELAY 366
	VDC R_HSR, NORMAL_HSR
	RASTER ROW + 2
	jmp STREAM

test_two:
	RUN .both, ROW, 200
	lda <data
	CHECK SR_RASTER
	lda <data + 1
	CHECK SR_RASTER
	TIME .second, ROW, 200, 640
	CHECK_RANGE 931, 932
	TIME .next, ROW, 200, 640
	CHECK_CYCLES 1365
	rts
.both:
	VDC R_HDR, $030B
	RASTER ROW + 2
	DELAY 515
	lda VDC_SR
	sta <data
	RASTER ROW + 3
	DELAY 40
	VDC R_HDR, NORMAL_HDR
	DELAY 200
	lda VDC_SR
	sta <data + 1
	rts
.second:
	RASTER ROW + 3
	bra .short
.next:
	RASTER ROW + 4
	jmp .short
.short:
	VDC R_HDR, $030B
	DELAY 586
	VDC R_HDR, NORMAL_HDR
	jmp STREAM

test_three:
	TIME .third, ROW, 200, 680
	CHECK_CYCLES 910
	TIME .next, ROW, 200, 680
	CHECK_CYCLES 1365
	rts
.third:
	RASTER ROW + 4
	bra .short
.next:
	RASTER ROW + 5
	jmp .short
.short:
	VDC R_HDR, $0303
	DELAY 626
	VDC R_HDR, NORMAL_HDR
	jmp STREAM

test_cut:
	TIME .cut, ROW, 400, 220
	CHECK_RANGE 991, 992
	TIME .next, ROW, 400, 220
	CHECK_CYCLES 1365
	rts
.cut:
	RASTER ROW + 2
	bra .wide
.next:
	RASTER ROW + 3
	jmp .wide
.wide:
	VDC R_HDR, $033F
	DELAY 166
	VDC R_HDR, NORMAL_HDR
	jmp STREAM

test_missing:
	lda #1
	sta <data + 2
	RUN .seen, ROW, 400
	lda <data
	CHECK SR_RASTER
	TIME .next, ROW, 400, 660
	CHECK_RANGE 1354, 1355
	stz <data + 2
	RUN .seen, ROW, 400
	lda <data
	CHECK 0
	TIME .next, ROW, 400, 660
	CHECK_CYCLES 1820
	rts
.seen:
	RASTER ROW + 2
	jsr .cut
	lda VDC_SR
	sta <data
	rts
.next:
	RASTER ROW + 3
	jsr .cut
	jmp STREAM
.cut:
	VDC R_HDR, $033F
	DELAY 170
	VDC R_HDR, NORMAL_HDR
	st0 #R_HSR
	lda <data + 2
	sta VDC_DH
	DELAY 396
	VDC R_HSR, NORMAL_HSR
	rts

test_hds:
	TIME .move, ROW, 455 + 57 - 10, 105
	CHECK_CYCLES 942
	TIME .move, ROW, 455 + 59 - 10, 105
	CHECK_CYCLES 910
	rts
.move:
	st0 #R_HSR
	st2 #5
	DELAY 70
	st2 #2
	RASTER ROW + 2
	jmp STREAM

test_hdw:
	TIME .move, ROW, 455 + 89 - 10, 105
	CHECK_CYCLES 942
	TIME .move, ROW, 455 + 91 - 10, 105
	CHECK_CYCLES 910
	rts
.move:
	st0 #R_HDR
	st1 #34
	DELAY 70
	st1 #31
	RASTER ROW + 2
	jmp STREAM

test_hde:
	VDC R_HSR, $0201
	TIME .move, ROW, 430 - 30, 55
	CHECK_RANGE 536, 537
	TIME .move, ROW, 432 - 30, 55
	CHECK_CYCLES 910
	rts
.move:
	RASTER ROW + 2
	st0 #R_HDR
	st2 #0
	DELAY 20
	st2 #3
	jmp STREAM

test_hsw:
	VDC R_HDR, $001F
	TIME .move, ROW, 441 - 30, 55
	CHECK_RANGE 536, 537
	TIME .move, ROW, 443 - 30, 55
	CHECK_CYCLES 910
	rts
.move:
	RASTER ROW + 2
	st0 #R_HSR
	st1 #1
	DELAY 20
	st1 #2
	jmp STREAM

test_352:
	lda #1
	sta VCE_CR
	VDC R_HSR, $0303
	VDC R_HDR, $062B
	jsr frame_wait
	TIME .hds, ROW, 455 + 52 - 10, 105
	CHECK_CYCLES 894
	TIME .hds, ROW, 455 + 54 - 10, 105
	CHECK_CYCLES 910
	TIME .hdw, ROW, 455 + 84 - 10, 105
	CHECK_CYCLES 894
	TIME .hdw, ROW, 455 + 86 - 10, 105
	CHECK_CYCLES 910
	rts
.hds:
	st0 #R_HSR
	st2 #1
	DELAY 70
	st2 #3
	RASTER ROW + 2
	jmp STREAM
.hdw:
	st0 #R_HDR
	st1 #41
	DELAY 70
	st1 #43
	RASTER ROW + 2
	jmp STREAM

test_512:
	lda #2
	sta VCE_CR
	VDC R_HSR, $0B02
	VDC R_HDR, $053F
	jsr frame_wait
	TIME .hds, ROW, 455 + 36 - 10, 105
	CHECK_CYCLES 894
	TIME .hds, ROW, 455 + 38 - 10, 105
	CHECK_CYCLES 910
	TIME .hdw, ROW, 455 + 100 - 10, 105
	CHECK_CYCLES 894
	TIME .hdw, ROW, 455 + 102 - 10, 105
	CHECK_CYCLES 910
	rts
.hds:
	st0 #R_HSR
	st2 #8
	DELAY 70
	st2 #11
	RASTER ROW + 2
	jmp STREAM
.hdw:
	st0 #R_HDR
	st1 #60
	DELAY 70
	st1 #63
	RASTER ROW + 2
	jmp STREAM

long_frame:
	lda #4
	sta VCE_CR
	jmp frame_wait

ZERO_AT	.macro
	jsr frame_wait
	RUN \1, \2, (\3) - 10
	lda <data
	CHECK 0
	lda <data + 1
	CHECK \4
	lda <data + 2
	CHECK 0
	lda <data + 3
	CHECK \5
	.endm

test_vsw:
	jsr long_frame
	ZERO_AT .move, 234, 544, 0, SR_RASTER
	ZERO_AT .move, 234, 546, SR_RASTER, 0
	rts
.move:
	st0 #R_VSR
	st1 #5
	DELAY 40
	st1 #2
	DELAY 3 * 455
	jmp watch_zero

test_vds:
	jsr long_frame
	ZERO_AT .move, 237, 544, 0, SR_RASTER
	ZERO_AT .move, 237, 546, SR_RASTER, 0
	rts
.move:
	st0 #R_VSR
	st2 #26
	DELAY 40
	st2 #23
watch_zero:
	VDC R_RCR, 64
	st0 #R_CR
	st1 #CR_BG + CR_RASTER
	DELAY 11000
	lda VDC_SR
	sta <data
	DELAY 400
	lda VDC_SR
	sta <data + 1
	DELAY 945
	lda VDC_SR
	sta <data + 2
	DELAY 400
	lda VDC_SR
	sta <data + 3
	rts

row_zero:
	VDC R_RCR, 64
	st0 #R_CR
	st1 #CR_BG + CR_RASTER
	DELAY 2001
	jmp STREAM

test_vdr:
	jsr long_frame
	TIME .move, 261, 544 - 10, 65
	CHECK_RANGE 4649, 4650
	TIME .move, 261, 546 - 10, 65
	CHECK_CYCLES RUN_NONE
	rts
.move:
	st0 #R_VDR
	st1 #7
	DELAY 40
	st1 #223
	st0 #R_CR
	st1 #CR_BG + CR_BLANK
	jmp STREAM

test_vcr:
	VDC R_VDR, 167
	VDC R_VCR, 80
	jsr long_frame
	TIME .move, 166, 544 - 10, 2085
	CHECK_CYCLES 34 * 455
	TIME .move, 166, 546 - 10, 2085
	CHECK_CYCLES RUN_NONE
	rts
.move:
	st0 #R_VCR
	st1 #4
	DELAY 40
	st1 #80
	jmp row_zero

test_height:
	VDC R_VCR, 255
	VDC R_VDR, 99
	jsr frame_wait
	TIME blank, 96, 200, 10
	CHECK_RANGE 1919, 1920
	VDC R_VDR, 231
	jsr frame_wait
	TIME blank, 220, 200, 10
	CHECK_RANGE 5559, 5560
	rts

blank:
	st0 #R_CR
	st1 #CR_BG + CR_BLANK
	jmp STREAM

test_high:
	VDC R_VCR, 0
	VDC R_VDR, 239
	jsr frame_wait
	TIME blank, 220, 200, 10
	CHECK_RANGE 6924, 6925
	jsr long_frame
	TIME blank, 220, 200, 10
	CHECK_RANGE 7379, 7380
	VDC R_VDR, 300
	jsr frame_wait
	TIME blank, 220, 200, 10
	CHECK_RANGE 7379, 7380
	VDC R_VDR, 511
	jsr frame_wait
	TIME blank, 220, 200, 10
	CHECK_RANGE 7379, 7380
	rts

; The sync cuts the last lines of the picture. HDS, first row, and cycles to wait after the change. The reads of the status are
; just before the blank, just after it, and one line later
CUT_LAST	.macro
	RUN .cut\@, \2, 200
	lda <data
	CHECK $00
	lda <data + 1
	CHECK SR_BLANK
	lda <data + 2
	CHECK $00
	bra .end\@
.cut\@:
	VDC R_CR, CR_BG + CR_BLANK
	VDC R_HSR, (\1) * 256 + CUT_HSW
	VDC R_HDR, CUT_HDR
	DELAY \3
	lda VDC_SR
	sta <data
	DELAY 14
	lda VDC_SR
	sta <data + 1
	DELAY 455
	lda VDC_SR
	sta <data + 2
	VDC R_HSR, NORMAL_HSR
	VDC R_HDR, NORMAL_HDR
	rts
.end\@:
	.endm

CUT_HSW	= 27
CUT_HDR	= $016D

test_last:
	jsr long_frame
	CUT_LAST 1, 221, 1190
	CUT_LAST 0, 221, 1180
	CUT_LAST 0, 215, 3910
	rts

; The sync cuts 33 lines around the start of the picture, from the row 240. HDS and RCR
CUT_FIRST	.macro
	TIME .cut\@, 240, 200, CUT_LINES * 455 + 60
	bra .end\@
.cut\@:
	VDC R_HSR, (\1) * 256 + CUT_HSW
	VDC R_HDR, CUT_HDR
	DELAY CUT_LINES * 455 - 30
	VDC R_HSR, NORMAL_HSR
	VDC R_HDR, NORMAL_HDR
	VDC R_RCR, \2
	VDC R_CR, CR_BG + CR_RASTER
	jmp STREAM
.end\@:
	.endm

CUT_LINES	= 33

test_first_rows:
	jsr long_frame
	CUT_FIRST 1, 64 + 20
	CHECK_CYCLES 43 * 455
	CUT_FIRST 0, 64 + 20
	CHECK_CYCLES RUN_NONE
	CUT_FIRST 0, 64 + 250
	CHECK_CYCLES 42 * 455
	rts
