---- MODULE ExamReducer ----
EXTENDS Integers, Sequences, FiniteSets

CONSTANTS Limit

VARIABLES
  mode,
  hasAudio,
  instantReveal,
  sectionOrder,
  allowedSubtypes,
  phase,
  curSec,
  resumeSec,
  resumeElapsed,
  submitted,
  completedCount,
  elapsed,
  runningElapsed,
  totalElapsed,
  answers,
  revealed,
  mistakes

vars == <<
  mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
  phase, curSec, resumeSec, resumeElapsed, submitted, completedCount,
  elapsed, runningElapsed, totalElapsed, answers, revealed, mistakes
>>

Sections == {"writing", "listening", "reading", "translation"}
Questions == {"qL", "qC", "qK"}

PoolSections(s) ==
  IF s \in {"reading", "translation"} THEN {"reading", "translation"} ELSE {s}

PoolElapsed(el, s) ==
  IF s \in {"reading", "translation"} THEN el["reading"] + el["translation"] ELSE el[s]

SubtypeOf(q) ==
  IF q = "qC" THEN "cloze"
  ELSE IF q = "qK" THEN "careful"
  ELSE "none"

Range(seq) == {seq[i] : i \in 1..Len(seq)}

NextUnsubmitted(order, afterSec, newSubmitted) ==
  LET idx == CHOOSE i \in 1..Len(order) : order[i] = afterSec
      offsets == 1..(Len(order) - 1)
      candidates == {order[((idx - 1 + k) % Len(order)) + 1] : k \in offsets}
      unsub == {s \in candidates : s \notin newSubmitted}
  IN IF unsub = {} THEN "none"
     ELSE LET firstK == CHOOSE k \in offsets :
                          /\ order[((idx - 1 + k) % Len(order)) + 1] \notin newSubmitted
                          /\ \A m \in 1..(k - 1) :
                               order[((idx - 1 + m) % Len(order)) + 1] \in newSubmitted
          IN order[((idx - 1 + firstK) % Len(order)) + 1]

SumElapsed(el, order) ==
  (IF "writing" \in Range(order) THEN el["writing"] ELSE 0) +
  (IF "listening" \in Range(order) THEN el["listening"] ELSE 0) +
  (IF "reading" \in Range(order) THEN el["reading"] ELSE 0) +
  (IF "translation" \in Range(order) THEN el["translation"] ELSE 0)

DoSubmitPool(poolSet, elMap) ==
  LET targets == {s \in poolSet \cap Range(sectionOrder) : s \notin submitted}
  IN IF targets = {} THEN
       UNCHANGED vars
     ELSE
       LET reconciledEl == IF runningElapsed > elMap[curSec]
                           THEN [elMap EXCEPT ![curSec] = runningElapsed]
                           ELSE elMap
           newSubmitted == submitted \cup targets
           newCompleted == [s \in Sections |->
                             IF s \in targets THEN completedCount[s] + 1 ELSE completedCount[s]]
           allSubmitted == Range(sectionOrder) \subseteq newSubmitted
       IN IF ~allSubmitted THEN
            IF curSec \in targets THEN
              LET nextS == NextUnsubmitted(sectionOrder, curSec, newSubmitted)
              IN /\ submitted' = newSubmitted
                 /\ completedCount' = newCompleted
                 /\ curSec' = nextS
                 /\ runningElapsed' = reconciledEl[nextS]
                 /\ elapsed' = reconciledEl
                 /\ UNCHANGED <<mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
                              phase, resumeSec, resumeElapsed, totalElapsed, answers, revealed, mistakes>>
            ELSE
              /\ submitted' = newSubmitted
              /\ completedCount' = newCompleted
              /\ elapsed' = reconciledEl
              /\ UNCHANGED <<mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
                           phase, curSec, resumeSec, resumeElapsed, runningElapsed,
                           totalElapsed, answers, revealed, mistakes>>
          ELSE
            LET lWrong == (hasAudio /\ "listening" \in Range(sectionOrder) /\ "qL" \notin revealed /\ answers["qL"] # "right")
                cWrong == ("reading" \in Range(sectionOrder) /\ "cloze" \in allowedSubtypes /\ "qC" \notin revealed /\ answers["qC"] # "right")
                kWrong == ("reading" \in Range(sectionOrder) /\ "careful" \in allowedSubtypes /\ "qK" \notin revealed /\ answers["qK"] # "right")
            IN
            /\ submitted' = newSubmitted
            /\ completedCount' = newCompleted
            /\ elapsed' = reconciledEl
            /\ phase' = "graded"
            /\ totalElapsed' = SumElapsed(reconciledEl, sectionOrder)
            /\ mistakes' = [
                 qL |-> mistakes["qL"] + (IF lWrong THEN 1 ELSE 0),
                 qC |-> mistakes["qC"] + (IF cWrong THEN 1 ELSE 0),
                 qK |-> mistakes["qK"] + (IF kWrong THEN 1 ELSE 0)
               ]
            /\ UNCHANGED <<mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
                         curSec, resumeSec, resumeElapsed, runningElapsed, answers, revealed>>

DoSubmit(targetSec, elMap) == DoSubmitPool({targetSec}, elMap)

Init ==
  /\ \/ /\ mode = "strict"
        /\ hasAudio = TRUE
        /\ instantReveal = FALSE
        /\ sectionOrder = <<"writing", "listening", "reading", "translation">>
        /\ allowedSubtypes = {"cloze", "careful"}
     \/ /\ mode = "strict"
        /\ hasAudio = FALSE
        /\ instantReveal = FALSE
        /\ sectionOrder = <<"writing", "listening", "reading", "translation">>
        /\ allowedSubtypes = {"cloze", "careful"}
     \/ /\ mode = "practice"
        /\ hasAudio = FALSE
        /\ instantReveal = TRUE
        /\ sectionOrder = <<"reading", "translation">>
        /\ allowedSubtypes = {"careful"}
     \/ /\ mode = "practice"
        /\ hasAudio = TRUE
        /\ instantReveal = TRUE
        /\ sectionOrder = <<"listening", "reading", "translation">>
        /\ allowedSubtypes = {"cloze", "careful"}
  /\ phase = "running"
  /\ curSec = sectionOrder[1]
  /\ resumeSec = "none"
  /\ resumeElapsed = 0
  /\ submitted = {}
  /\ completedCount = [s \in Sections |-> 0]
  /\ elapsed = [s \in Sections |-> 0]
  /\ runningElapsed = 0
  /\ totalElapsed = 0
  /\ answers = [q \in Questions |-> "none"]
  /\ revealed = {}
  /\ mistakes = [q \in Questions |-> 0]

TogglePause ==
  \/ /\ phase = "running"
     /\ phase' = "paused"
     /\ resumeSec' = curSec
     /\ resumeElapsed' = runningElapsed
     /\ UNCHANGED <<mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
                  curSec, submitted, completedCount, elapsed, runningElapsed,
                  totalElapsed, answers, revealed, mistakes>>
  \/ /\ phase = "paused"
     /\ phase' = "running"
     /\ curSec' = resumeSec
     /\ runningElapsed' = resumeElapsed
     /\ resumeSec' = "none"
     /\ resumeElapsed' = 0
     /\ UNCHANGED <<mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
                  submitted, completedCount, elapsed, totalElapsed, answers, revealed, mistakes>>

PausedNoOp ==
  /\ phase = "paused"
  /\ UNCHANGED vars

PickListening(ans) ==
  /\ phase = "running"
  /\ curSec = "listening"
  /\ ans \in {"right", "wrong"}
  /\ answers' = [answers EXCEPT !["qL"] = ans]
  /\ IF instantReveal THEN
       LET already == "qL" \in revealed
       IN /\ revealed' = revealed \cup {"qL"}
          /\ mistakes' = [mistakes EXCEPT !["qL"] =
               @ + (IF ~already /\ hasAudio /\ ans = "wrong" THEN 1 ELSE 0)]
     ELSE
       UNCHANGED <<revealed, mistakes>>
  /\ UNCHANGED <<mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
               phase, curSec, resumeSec, resumeElapsed, submitted, completedCount,
               elapsed, runningElapsed, totalElapsed>>

PickReading(q, ans) ==
  /\ phase = "running"
  /\ curSec = "reading"
  /\ q \in {"qC", "qK"}
  /\ SubtypeOf(q) \in allowedSubtypes
  /\ ans \in {"right", "wrong"}
  /\ LET deselect == (q = "qK" /\ answers[q] = ans)
         nextAns == IF deselect THEN "none" ELSE ans
     IN
     /\ answers' = [answers EXCEPT ![q] = nextAns]
     /\ IF instantReveal /\ ~deselect THEN
          LET already == q \in revealed
          IN /\ revealed' = revealed \cup {q}
             /\ mistakes' = [mistakes EXCEPT ![q] =
                  @ + (IF ~already /\ ans = "wrong" THEN 1 ELSE 0)]
        ELSE
          UNCHANGED <<revealed, mistakes>>
  /\ UNCHANGED <<mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
               phase, curSec, resumeSec, resumeElapsed, submitted, completedCount,
               elapsed, runningElapsed, totalElapsed>>

RevealPractice(q) ==
  /\ phase = "running"
  /\ mode = "practice"
  /\ q \in Questions
  /\ \/ q = "qL"
     \/ (q \in {"qC", "qK"} /\ SubtypeOf(q) \in allowedSubtypes)
  /\ LET already == q \in revealed
         isWrong == answers[q] = "wrong"
         audioOk == (q # "qL" \/ hasAudio)
     IN /\ revealed' = revealed \cup {q}
        /\ mistakes' = [mistakes EXCEPT ![q] =
             @ + (IF ~already /\ isWrong /\ audioOk THEN 1 ELSE 0)]
  /\ UNCHANGED <<mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
               phase, curSec, resumeSec, resumeElapsed, submitted, completedCount,
               elapsed, runningElapsed, totalElapsed, answers>>

JumpSection(s) ==
  /\ phase = "running"
  /\ s \in Range(sectionOrder)
  /\ ~(mode = "strict" /\ s \in submitted)
  /\ curSec' = s
  /\ runningElapsed' = elapsed[s]
  /\ UNCHANGED <<mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
               phase, resumeSec, resumeElapsed, submitted, completedCount,
               elapsed, totalElapsed, answers, revealed, mistakes>>

Tick ==
  /\ phase = "running"
  /\ PoolElapsed(elapsed, curSec) < Limit
  /\ LET nextT == elapsed[curSec] + 1
         nextEl == [elapsed EXCEPT ![curSec] = nextT]
     IN IF mode = "strict" /\ PoolElapsed(nextEl, curSec) = Limit THEN
          DoSubmitPool(PoolSections(curSec), nextEl)
        ELSE
          /\ elapsed' = nextEl
          /\ runningElapsed' = nextT
          /\ UNCHANGED <<mode, hasAudio, instantReveal, sectionOrder, allowedSubtypes,
                       phase, curSec, resumeSec, resumeElapsed, submitted, completedCount,
                       totalElapsed, answers, revealed, mistakes>>

SubmitCurrent ==
  /\ phase = "running"
  /\ DoSubmit(curSec, elapsed)

SubmitExplicit(s) ==
  /\ phase = "running"
  /\ s \in Range(sectionOrder)
  /\ DoSubmit(s, elapsed)

GradedDone ==
  /\ phase = "graded"
  /\ UNCHANGED vars

Next ==
  \/ TogglePause
  \/ PausedNoOp
  \/ \E ans \in {"right", "wrong"} : PickListening(ans)
  \/ \E q \in {"qC", "qK"}, ans \in {"right", "wrong"} : PickReading(q, ans)
  \/ \E q \in Questions : RevealPractice(q)
  \/ \E s \in Sections : JumpSection(s)
  \/ Tick
  \/ SubmitCurrent
  \/ \E s \in Sections : SubmitExplicit(s)
  \/ GradedDone

Spec == Init /\ [][Next]_vars

TypeOK ==
  /\ mode \in {"strict", "practice"}
  /\ hasAudio \in BOOLEAN
  /\ instantReveal \in BOOLEAN
  /\ phase \in {"running", "paused", "graded"}
  /\ curSec \in Sections
  /\ resumeSec \in Sections \cup {"none"}
  /\ submitted \subseteq Sections
  /\ \A s \in Sections : completedCount[s] \in 0..2
  /\ \A s \in Sections : elapsed[s] \in 0..Limit
  /\ runningElapsed \in 0..Limit
  /\ totalElapsed \in 0..(3 * Limit)
  /\ \A q \in Questions : answers[q] \in {"none", "right", "wrong"}
  /\ revealed \subseteq Questions
  /\ \A q \in Questions : mistakes[q] \in 0..2

IdempotentSectionSubmit ==
  \A s \in Sections : completedCount[s] <= 1

AtMostOneMistakePerQuestion ==
  \A q \in Questions : mistakes[q] <= 1

NoOutOfScopeListeningMistake ==
  (~hasAudio \/ "listening" \notin Range(sectionOrder)) => mistakes["qL"] = 0

SubtypeGuardHolds ==
  \A q \in {"qC", "qK"} :
    (SubtypeOf(q) \notin allowedSubtypes) => (answers[q] = "none" /\ q \notin revealed)

AllSectionsSubmittedWhenGraded ==
  (phase = "graded") => (Range(sectionOrder) \subseteq submitted)

TotalElapsedMatchesSections ==
  (phase = "graded") => (totalElapsed = SumElapsed(elapsed, sectionOrder))
====
