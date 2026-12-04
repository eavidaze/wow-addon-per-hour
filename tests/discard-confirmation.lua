return function(t,fresh)
    local equal=t.equal
    fresh()
    local session,panels,store=PerHour.Session,PerHour.SessionPanels,PerHour.Stores.Sessions
    session:Start(); t.tick(10); t.finish()
    local archived=store:GetHistory()[1]
    session:Start(); t.tick(30)
    t.event("CHAT_MSG_MONEY","You loot 1 Gold")
    session:Save(); panels:ShowCurrent()
    local current=session.Current
    local actions=PerHour.Dashboard.Frame.Actions
    actions.discard:Click()
    local dialog=panels.DiscardDialog
    equal(dialog:IsShown(),true,"Discard requires confirmation")
    equal(dialog.TitleText:GetText(),"Confirm","Discard uses the shared short confirmation title")
    equal(rawget(dialog,"BrandText"),nil,"Discard omits branding to keep its compact header clear")
    equal(session.Current,current,"requesting Discard preserves the current session")
    t.tick(5)
    equal(session.Current.duration,35,"capture continues while Discard awaits confirmation")
    dialog.Actions.cancel:Click()
    equal(session.Current,current,"Cancel preserves the running session")
    equal(session.Current.paused,false,"Cancel does not pause the session")
    equal(panels.DiscardTarget,nil,"Cancel clears the pending discard target")
    session:Pause(); actions.discard:Click(); dialog.CloseButton:Click()
    equal(session.Current.paused,true,"closing Discard preserves the paused state")
    equal(panels.DiscardTarget,nil,"closing Discard clears its target")
    session:Finish(); panels:ShowRename(session:GetSnapshot(true),true)
    session:Discard(); dialog.Actions.discard:Click(); t.tick(0)
    equal(session.Current,nil,"confirming Discard clears the current session")
    equal(store:ReadCurrent(),nil,"Discard removes the saved current checkpoint")
    equal(#store:GetHistory(),1,"Discard does not archive the current session or remove history")
    equal(store:GetHistory()[1],archived,"Discard preserves existing archived records")
    equal(panels.Details:IsShown(),false,"Discard closes live Details")
    equal(panels.FinishDialog:IsShown(),false,"Discard closes a pending Finish confirmation")
    equal(panels.RenameDialog:IsShown(),false,"Discard closes the live session's Rename dialog")
    equal(dialog:IsShown(),false,"Discard closes its confirmation")
    equal(actions.primary:GetText(),"Start","Discard waits for another Start")
    for _,module in pairs(PerHour.Modules) do
        equal(module.State.Element,0,"Discard resets metric totals")
        equal(module.State.Time,0,"Discard resets metric time")
    end
    session:Start(); local nextID=session.Current.id
    dialog.Actions.discard:Click()
    equal(session.Current.id,nextID,"a reused discard dialog cannot discard a replacement session")
    equal(session:Discard(current.id),false,"an old discard target cannot discard a new session")
    session:Discard(); local pending=panels.DiscardTarget
    t.finish()
    equal(dialog:IsShown(),false,"Finish closes that session's pending Discard confirmation")
    session:Start()
    equal(session:Discard(pending),false,"a finished session's discard target remains invalid")
    session:Discard(); dialog.Actions.discard:Click()
    local checkpoint,settings,history=t.copy(PerHourRevampSession),t.copy(PerHourRevampSettings),t.copy(PerHourRevampHistory)
    t.fresh(checkpoint,settings,history,true)
    equal(PerHour.Session.Current,nil,"reload does not restore a discarded checkpoint")
    equal(#PerHour.Stores.Sessions:GetHistory(),2,"reload retains saved history after Discard")

    fresh(); session=PerHour.Session
    session:Start(); t.tick(10); checkpoint=t.copy(PerHourRevampSession)
    t.reload(checkpoint,0,{autoReply=false})
    session,panels=PerHour.Session,PerHour.SessionPanels
    equal(session.CheckingPlayed,true,"the fixture is awaiting continuity verification")
    session:Discard(); panels.DiscardDialog.Actions.discard:Click()
    equal(session.CheckingPlayed,false,"Discard cancels pending continuity verification")
    session:Start(); nextID=session.Current.id
    t.event("TIME_PLAYED_MSG",t.playedTime(),0); t.tick(11)
    equal(session.Current.id,nextID,"late verification replies and timeout preserve the next session")
    equal(session.Current.needsReview,nil,"a discarded verification timeout cannot mark the next session")
end
