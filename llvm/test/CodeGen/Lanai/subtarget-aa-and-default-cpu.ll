; REQUIRES: asserts
; RUN: llc -mtriple=lanai < %s | FileCheck %s --check-prefix=ASM
; RUN: llc -mtriple=lanai -enable-aa-sched-mi=0 < %s | FileCheck %s --check-prefix=NO-AA
; RUN: llc -mtriple=lanai -mcpu="" -debug-only=machine-scheduler -o /dev/null < %s 2>&1 \
; RUN:   | FileCheck %s --check-prefix=SCHED

; Verify that:
; 1. LanaiSubtarget enables AliasAnalysis in MachineScheduler (useAA() == true),
;    allowing the TBAA-disjoint load to be scheduled ahead of the store.
; 2. An empty CPU string defaults to "generic" when initializing
;    LanaiGenSubtargetInfo, activating LanaiSchedModel (load latency 2 and the
;    scoreboard hazard recognizer) rather than MCSchedModel::Default (latency 4).

; ASM-LABEL: tbaa_store_load:
; ASM:       ld 0[%r7], %r{{[0-9]+}}
; ASM-NEXT:  add %r{{[0-9]+}}, 0x1, %rv
; ASM-NEXT:  st %r18, 0[%r6]

; NO-AA-LABEL: tbaa_store_load:
; NO-AA:       st %r18, 0[%r6]
; NO-AA-NEXT:  ld 0[%r7], %r{{[0-9]+}}
; NO-AA-NEXT:  add %r{{[0-9]+}}, 0x1, %rv

; SCHED-NOT:   is not a recognized processor
; SCHED-LABEL: tbaa_store_load:%bb.0
; SCHED:       Using scoreboard hazard recognizer: Depth = 2
; SCHED:       SU({{[0-9]+}}):   SW_RI
; SCHED-NEXT:    # preds left       : 2
; SCHED-NEXT:    # succs left       : 0
; SCHED:       SU({{[0-9]+}}):   %{{[0-9]+}}:gpr = LDW_RI
; SCHED-NEXT:    # preds left       : 1
; SCHED-NEXT:    # succs left       : 1
; SCHED:         Successors:
; SCHED-NEXT:      SU({{[0-9]+}}): Data Latency=2

define i32 @tbaa_store_load(ptr inreg %a, ptr inreg %b, i32 inreg %v) {
entry:
  store i32 %v, ptr %a, align 4, !tbaa !2
  %x = load i32, ptr %b, align 4, !tbaa !5
  %y = add i32 %x, 1
  ret i32 %y
}

!0 = !{!"omnipotent char", !1, i64 0}
!1 = !{!"Simple C/C++ TBAA"}
!2 = !{!3, !3, i64 0}
!3 = !{!"int", !0, i64 0}
!4 = !{!"float", !0, i64 0}
!5 = !{!4, !4, i64 0}
