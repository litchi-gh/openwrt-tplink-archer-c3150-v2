/* SPDX-License-Identifier: GPL-2.0-only */
/* RAM handoff for validating the V25 flash-root OpenWrt image. */
	.syntax unified
	.arm
	.section .text
	.global _start
	.type _start, %function

_start:
	mov	r8, r0
	mov	r9, r1
	mov	r10, r2
	mrc	p15, 0, r4, c1, c0, 0
	bic	r4, r4, #1
	bic	r4, r4, #4
	bic	r4, r4, #0x1000
	mcr	p15, 0, r4, c1, c0, 0
	dsb	sy
	isb
	ldr	r4, =0x18000300
	adr	r5, message
1:
	ldrb	r6, [r5], #1
	cmp	r6, #0
	beq	2f
3:
	ldrb	r7, [r4, #5]
	tst	r7, #0x20
	beq	3b
	strb	r6, [r4]
	b	1b
2:
	mov	r0, r8
	mov	r1, r9
	mov	r2, r10
	ldr	r3, =0x00009000
	bx	r3
	.align 2
message:
	.asciz	"\r\nC3150 V25 USB FLASH-ROOT TEST HANDOFF\r\n"
	.ltorg
