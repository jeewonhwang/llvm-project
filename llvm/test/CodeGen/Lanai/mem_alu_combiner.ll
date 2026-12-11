; RUN: llc < %s -mtriple=lanai -verify-machineinstrs | FileCheck %s
; RUN: llc < %s -mtriple=lanai -verify-machineinstrs -lanai-enable-mem-alu-combiner=0 | \
; RUN:   FileCheck %s -check-prefix=CHECK-DIS

; CHECK-LABEL: sum,
; CHECK: ld [%r{{[0-9]+}}++], %r{{[0-9]+}}{{$}}
; CHECK-DIS-LABEL: sum,
; CHECK-DIS-NOT: ++],

define i32 @sum(ptr inreg nocapture readonly %data, i32 inreg %n) {
entry:
  %cmp6 = icmp sgt i32 %n, 0
  br i1 %cmp6, label %for.body.preheader, label %for.cond.cleanup

for.body.preheader:                               ; preds = %entry
  br label %for.body

for.cond.cleanup.loopexit:                        ; preds = %for.body
  %add.lcssa = phi i32 [ %add, %for.body ]
  br label %for.cond.cleanup

for.cond.cleanup:                                 ; preds = %for.cond.cleanup.loopexit, %entry
  %sum_.0.lcssa = phi i32 [ 0, %entry ], [ %add.lcssa, %for.cond.cleanup.loopexit ]
  ret i32 %sum_.0.lcssa

for.body:                                         ; preds = %for.body.preheader, %for.body
  %i.08 = phi i32 [ %inc, %for.body ], [ 0, %for.body.preheader ]
  %sum_.07 = phi i32 [ %add, %for.body ], [ 0, %for.body.preheader ]
  %arrayidx = getelementptr inbounds i32, ptr %data, i32 %i.08
  %0 = load i32, ptr %arrayidx, align 4
  %add = add nsw i32 %0, %sum_.07
  %inc = add nuw nsw i32 %i.08, 1
  %exitcond = icmp eq i32 %inc, %n
  br i1 %exitcond, label %for.cond.cleanup.loopexit, label %for.body
}

; Verify that consecutive memory operations in the same block (e.g. a word copy
; loop) both get combined rather than skipping the store after erasing the load.
; CHECK-LABEL: copy_words:
; CHECK: ld [%r{{[0-9]+}}++], %r{{[0-9]+}}
; CHECK: st %r{{[0-9]+}}, [%r{{[0-9]+}}++]
; CHECK-DIS-LABEL: copy_words:
; CHECK-DIS-NOT: ++]
define void @copy_words(ptr inreg nocapture %dst, ptr inreg nocapture readonly %src, i32 inreg %n) {
entry:
  %cmp = icmp sgt i32 %n, 0
  br i1 %cmp, label %loop, label %exit

loop:
  %d = phi ptr [ %dst, %entry ], [ %d.inc, %loop ]
  %s = phi ptr [ %src, %entry ], [ %s.inc, %loop ]
  %rem = phi i32 [ %n, %entry ], [ %rem.dec, %loop ]
  %v = load i32, ptr %s, align 4
  store i32 %v, ptr %d, align 4
  %s.inc = getelementptr inbounds i8, ptr %s, i32 4
  %d.inc = getelementptr inbounds i8, ptr %d, i32 4
  %rem.dec = add nsw i32 %rem, -1
  %done = icmp eq i32 %rem.dec, 0
  br i1 %done, label %exit, label %loop

exit:
  ret void
}
