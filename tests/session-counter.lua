return function(t,fresh)
    local equal=t.equal
    fresh()
    local session,store,panels=PerHour.Session,PerHour.Stores.Sessions,PerHour.SessionPanels
    equal(store:GetNextNumber(),1,"a missing counter starts at one")
    session:Start()
    local discardedID=session.Current.id
    equal(session.Current.name,"Elwynn Forest - 1","Start suggests the stored counter without a date")
    equal(store:GetNextNumber(),1,"Start does not consume a number")
    session:Rename("Elwynn Forest - 40")
    session:Discard(); panels.DiscardDialog.Actions.discard:Click()
    equal(store:GetNextNumber(),1,"discarding an edited number does not advance the counter")
    session:Start()
    equal(session.Current.id ~= discardedID,true,"reusing a display number still creates an independent session ID")
    equal(session.Current.name,"Elwynn Forest - 1","discarded numbers are reused")
    local startedAt=session.Current.startedAt
    session:Finish(); panels.FinishNameInput:SetText("Elwynn Forest - 10")
    panels.FinishDialog.Actions.cancel:Click()
    equal(store:GetNextNumber(),1,"canceling an edited Finish draft does not advance the counter")
    equal(session.Current.name,"Elwynn Forest - 1","canceling Finish preserves the suggested number")
    session:Finish(); panels.FinishNameInput:SetText("  Elwynn Forest - 10  ")
    panels.FinishDialog.Actions.finish:Click()
    local record=store:GetHistory()[1]
    equal(record.name,"Elwynn Forest - 10","Finish saves the edited name and number")
    equal(record.number,nil,"a changed number is a custom title and consumes no counter")
    equal(record.startedAt,startedAt,"numbered names preserve the independent start timestamp")
    equal(type(record.finishedAt),"number","numbered sessions retain their finish timestamp")
    equal(store:GetNextNumber(),1,"saving an edited number leaves the suggestion counter unchanged")
    session:Start(); session:Finish(); panels.FinishDialog.Actions.finish:Click()
    record=store:GetHistory()[1]
    equal(record.name,"Elwynn Forest - 1","saving the complete suggestion preserves its name")
    equal(record.number,1,"using the whole suggestion assigns its number to the archived record")
    equal(PerHourRevampSession.nextSessionNumber,2,"only using the whole suggestion persists its successor")
    panels:ShowRename(record,false)
    panels.NameInput:SetText("Elwynn Forest - 99"); panels.RenameDialog.Actions.save:Click()
    equal(record.number,1,"post-save Rename does not rewrite the assigned number")
    equal(store:GetNextNumber(),2,"post-save Rename does not change the counter")

    local checkpoint,settings,history=t.copy(PerHourRevampSession),t.copy(PerHourRevampSettings),t.copy(PerHourRevampHistory)
    t.fresh(checkpoint,settings,history,true)
    session,store,panels=PerHour.Session,PerHour.Stores.Sessions,PerHour.SessionPanels
    equal(store:GetNextNumber(),2,"the persisted counter survives reload")
    session:Start()
    equal(session.Current.name,"Elwynn Forest - 2","the next session uses the saved number")
    session:Rename("Evening farm"); t.finish()
    equal(store:GetHistory()[1].number,nil,"a custom name does not receive a suggestion number")
    equal(store:GetNextNumber(),2,"saving a custom title leaves the counter unchanged")
    session:Start(); session:Rename("Westfall - 2"); t.finish()
    equal(store:GetNextNumber(),2,"keeping only the suggested number does not consume it")
    session:Start(); session:Rename("Elwynn Forest - 1"); t.finish()
    equal(store:GetNextNumber(),2,"saving a lower edited number does not consume the suggestion")
    session:Start(); session:Rename("Elwynn Forest - 1"); t.finish()
    equal(store:GetNextNumber(),2,"duplicate numbers do not trigger a search for a free number")
    record=store:GetHistory()[1]; store:Delete(record)
    equal(store:GetNextNumber(),2,"deleting an archived session does not change the counter")
    session:Start(); session:Finish()
    panels.FinishNameInput:SetText(" Elwynn Forest - 2 "); panels.FinishDialog.Actions.finish:Click()
    equal(store:GetNextNumber(),2,"even added whitespace means the whole suggestion was not used unchanged")
    session:Start(); session:Finish(); panels.FinishDialog.Actions.finish:Click()
    equal(store:GetNextNumber(),3,"accepting the next complete suggestion increments exactly once")

    -- Existing version-2 data has no counter and must not be scanned or renamed.
    checkpoint,settings,history=t.copy(PerHourRevampSession),t.copy(PerHourRevampSettings),t.copy(PerHourRevampHistory)
    checkpoint.nextSessionNumber=nil
    checkpoint.sequence=800
    local oldRecord=history.characters[store.Character].sessions[1]
    oldRecord.number=nil
    oldRecord.name="Elwynn Forest - Nov 27, 2026 14:54"
    t.fresh(checkpoint,settings,history,true)
    session,store=PerHour.Session,PerHour.Stores.Sessions
    equal(store:GetHistory()[1].name,oldRecord.name,"existing history titles are preserved without migration")
    equal(store:GetHistory()[1].number,nil,"existing history does not receive backfilled numbers")
    session:Start()
    equal(session.Current.name,"Elwynn Forest - 1","old history and the ID sequence do not seed the new counter")
    session:Rename("Existing current title")
    session:Save(); checkpoint=t.copy(PerHourRevampSession)
    t.reload(checkpoint,0)
    session,store=PerHour.Session,PerHour.Stores.Sessions
    equal(session.Current.name,"Existing current title","restoring a current session does not rewrite its title")
    equal(store:GetNextNumber(),1,"reload does not consume a number")
    t.finish()
    equal(store:GetNextNumber(),1,"an existing custom title does not consume the counter at Finish")

    checkpoint,settings,history=t.copy(PerHourRevampSession),t.copy(PerHourRevampSettings),t.copy(PerHourRevampHistory)
    t.characterID="Player-Other"
    t.fresh(nil,nil,t.copy(history),false)
    equal(PerHour.Stores.Sessions:GetNextNumber(),1,"another character starts with its own counter")
    PerHour.Session:Start(); t.finish()
    t.characterID=nil
    t.fresh(checkpoint,settings,history,false)
    equal(PerHour.Stores.Sessions:GetNextNumber(),1,"another character's save leaves the original counter unchanged")
end
