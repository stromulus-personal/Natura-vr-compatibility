{
  Builds Natura - VR Compatibility.esp from Natura 4.0.5.

  Target artifact:
    Natura-77826-4-0-5-1696964402.7z
    SHA-256 1484FF44C67AF90542CF737BC16826F2051662041200AB8B491439125E1F8E17

  Run with xEdit 4.1.5f in TES5VR mode. The script validates every pinned
  EditorID and relevant array shape before it writes an output plugin.
}
unit UserScript;

const
  PATCH_FILE_NAME = 'Natura - VR Compatibility.esp';
  NATURA_FILE_NAME = 'Natura.esp';

var
  NaturaFile: IInterface;
  PatchFile: IInterface;

//============================================================================
procedure Require(Condition: Boolean; MessageText: string);
begin
  if not Condition then
    raise Exception.Create(MessageText);
end;

//============================================================================
function FindLoadedFile(FileName: string): IInterface;
var
  i: Integer;
  Candidate: IInterface;
begin
  Result := nil;
  for i := 0 to FileCount - 1 do begin
    Candidate := FileByIndex(i);
    if SameText(GetFileName(Candidate), FileName) then begin
      Result := Candidate;
      Exit;
    end;
  end;
end;

//============================================================================
function RequireSourceRecord(LocalFormID: Cardinal; ExpectedEditorID: string;
  ExpectedSignature: string): IInterface;
var
  RecordGroup: IInterface;
begin
  RecordGroup := GroupBySignature(NaturaFile, ExpectedSignature);
  Require(Assigned(RecordGroup), 'Natura has no ' + ExpectedSignature + ' group');
  Result := MainRecordByEditorID(RecordGroup, ExpectedEditorID);
  Require(Assigned(Result), 'Missing Natura record ' + IntToHex(LocalFormID, 8) +
    ' (' + ExpectedEditorID + ')');
  Require(EditorID(Result) = ExpectedEditorID,
    'Form ' + IntToHex(LocalFormID, 8) + ' is ' + EditorID(Result) +
      '; expected ' + ExpectedEditorID);
  Require(Signature(Result) = ExpectedSignature,
    ExpectedEditorID + ' has signature ' + Signature(Result) + '; expected ' + ExpectedSignature);
  Require(FixedFormID(Result) = LocalFormID,
    ExpectedEditorID + ' has file-relative FormID ' +
      IntToHex(FixedFormID(Result), 8) + '; expected ' +
      IntToHex(LocalFormID, 8));
end;

//============================================================================
function CopyOverride(LocalFormID: Cardinal; ExpectedEditorID: string;
  ExpectedSignature: string): IInterface;
var
  Source: IInterface;
begin
  Source := RequireSourceRecord(LocalFormID, ExpectedEditorID, ExpectedSignature);
  AddRequiredElementMasters(Source, PatchFile, False);
  Result := wbCopyElementToFile(Source, PatchFile, False, True);
  Require(Assigned(Result), 'Could not copy override for ' + ExpectedEditorID);
end;

//============================================================================
procedure RequireEffectBase(EffectItem: IInterface; ExpectedEditorID: string);
var
  BaseEffectElement: IInterface;
  BaseEffectRecord: IInterface;
begin
  BaseEffectElement := ElementBySignature(EffectItem, 'EFID');
  Require(Assigned(BaseEffectElement), 'Effect item has no EFID; expected ' + ExpectedEditorID);
  BaseEffectRecord := LinksTo(BaseEffectElement);
  Require(Assigned(BaseEffectRecord), 'Effect EFID does not resolve; expected ' + ExpectedEditorID);
  Require(EditorID(BaseEffectRecord) = ExpectedEditorID,
    'Effect is ' + EditorID(BaseEffectRecord) + '; expected ' + ExpectedEditorID);
end;

//============================================================================
procedure RemoveKeywordAt(LocalFormID: Cardinal; ExpectedEditorID: string;
  ExpectedSignature: string; KeywordIndex: Integer;
  ExpectedKeywordFormID: Cardinal; ExpectedCount: Integer);
var
  RecordOverride: IInterface;
  Keywords: IInterface;
  KeywordElement: IInterface;
  ActualFormID: Cardinal;
begin
  RecordOverride := CopyOverride(LocalFormID, ExpectedEditorID, ExpectedSignature);
  Keywords := ElementBySignature(RecordOverride, 'KWDA');
  Require(Assigned(Keywords), ExpectedEditorID + ' has no KWDA');
  Require(ElementCount(Keywords) = ExpectedCount,
    Format('%s has %d keywords; expected %d', [ExpectedEditorID, ElementCount(Keywords), ExpectedCount]));
  Require((KeywordIndex >= 0) and (KeywordIndex < ElementCount(Keywords)),
    Format('%s has no keyword index %d', [ExpectedEditorID, KeywordIndex]));

  KeywordElement := ElementByIndex(Keywords, KeywordIndex);
  ActualFormID := GetNativeValue(KeywordElement);
  Require(ActualFormID = ExpectedKeywordFormID,
    ExpectedEditorID + ' keyword #' + IntToStr(KeywordIndex) + ' is ' +
      IntToHex(ActualFormID, 8) + '; expected ' +
      IntToHex(ExpectedKeywordFormID, 8));

  RemoveByIndex(Keywords, KeywordIndex, True);
  Require(ElementCount(Keywords) = ExpectedCount - 1,
    Format('%s still has %d keywords after removal; expected %d',
      [ExpectedEditorID, ElementCount(Keywords), ExpectedCount - 1]));
  SetElementNativeValues(RecordOverride, 'KSIZ', ElementCount(Keywords));
  KeywordElement := nil;
  AddMessage('Patched ' + ExpectedEditorID + ': removed unresolved keyword ' +
    IntToHex(ExpectedKeywordFormID, 8));
end;

//============================================================================
procedure PatchAspectOfFury;
var
  EffectRecord: IInterface;
  EffectData: IInterface;
  EffectDataValues: IInterface;
  ActorValueElement: IInterface;
  SpellRecord: IInterface;
  Effects: IInterface;
  Effect0: IInterface;
  Effect1: IInterface;
begin
  EffectRecord := CopyOverride($04000817, 'NAT_AspectofFuryFFSelf50', 'MGEF');
  EffectData := ElementBySignature(EffectRecord, 'DATA');
  Require(Assigned(EffectData), 'NAT_AspectofFuryFFSelf50 has no Magic Effect Data');
  EffectDataValues := ElementBySignature(EffectData, 'DATA');
  Require(Assigned(EffectDataValues), 'NAT_AspectofFuryFFSelf50 has no DATA - Data');
  ActorValueElement := ElementByPath(EffectDataValues, 'Actor Value');
  Require(Assigned(ActorValueElement), 'NAT_AspectofFuryFFSelf50 DATA has no Actor Value');
  Require(GetNativeValue(ActorValueElement) = 85,
    'NAT_AspectofFuryFFSelf50 Actor Value is not Weapon Speed Mult (85)');
  SetNativeValue(ActorValueElement, 157);
  Require(GetNativeValue(ActorValueElement) = 157,
    'Could not set NAT_AspectofFuryFFSelf50 Actor Value to Stamina Rate Mult (157)');
  SetElementEditValues(EffectRecord, 'DNAM',
    'Your Stamina regenerates <mag>% faster for <dur> seconds. Cost <50> Magicka.');

  SpellRecord := CopyOverride($0400081E, 'DAR_AspectofFury', 'SPEL');
  Effects := ElementByPath(SpellRecord, 'Effects');
  Require(Assigned(Effects), 'DAR_AspectofFury has no Effects array');
  Require(ElementCount(Effects) = 3,
    Format('DAR_AspectofFury has %d effects; expected 3', [ElementCount(Effects)]));

  Effect0 := ElementByIndex(Effects, 0);
  Effect1 := ElementByIndex(Effects, 1);
  RequireEffectBase(Effect0, 'NAT_AspectofFuryFFSelf50');
  RequireEffectBase(Effect1, 'NAT_AspectofFuryFFSelf50Dummy');
  SetElementEditValues(Effect0, 'EFIT\Magnitude', '100.000000');
  Remove(Effect1);

  AddMessage('Patched Aspect of Fury: +100% Stamina regeneration for 10 seconds');
end;

//============================================================================
procedure PatchWildnessRecord(LocalFormID: Cardinal; ExpectedEditorID: string;
  ExpectedSignature: string);
var
  SourceRecord: IInterface;
  RecordOverride: IInterface;
  FeralityEffect: IInterface;
  Effects: IInterface;
  Effect0: IInterface;
  Effect1: IInterface;
begin
  SourceRecord := RequireSourceRecord(LocalFormID, ExpectedEditorID, ExpectedSignature);
  Require(Signature(SourceRecord) = ExpectedSignature,
    ExpectedEditorID + ' has signature ' + Signature(SourceRecord) + '; expected ' + ExpectedSignature);

  RecordOverride := CopyOverride(LocalFormID, ExpectedEditorID, ExpectedSignature);
  FeralityEffect := RequireSourceRecord($04000BD3, 'NAT_FeralityFFSelfArea100', 'MGEF');
  AddRequiredElementMasters(FeralityEffect, PatchFile, False);

  Effects := ElementByPath(RecordOverride, 'Effects');
  Require(Assigned(Effects), ExpectedEditorID + ' has no Effects array');
  Require(ElementCount(Effects) = 4,
    Format('%s has %d effects; expected 4', [ExpectedEditorID, ElementCount(Effects)]));

  Effect0 := ElementByIndex(Effects, 0);
  Effect1 := ElementByIndex(Effects, 1);
  RequireEffectBase(Effect0, 'NAT_WildnessFFSelfArea100');
  if ExpectedSignature = 'SPEL' then
    RequireEffectBase(Effect1, 'NAT_WildnessFFSelfArea100Dummy')
  else
    RequireEffectBase(Effect1, 'NAT_WildnessFFSelfArea100');

  SetEditValue(ElementBySignature(Effect0, 'EFID'), Name(FeralityEffect));
  Remove(Effect1);
  AddMessage('Patched ' + ExpectedEditorID + ': Wildness now grants +20% physical damage');
end;

//============================================================================
procedure SetHeaderMetadata;
var
  Header: IInterface;
begin
  Header := ElementByIndex(PatchFile, 0);
  Require(Assigned(Header), 'Patch file header was not created');
  SetElementEditValues(Header, 'CNAM', 'Stromulus Studios');
  SetElementEditValues(Header, 'SNAM',
    'Natura 4.0.5 compatibility patch for Skyrim VR. Requires the original Natura mod.');
end;

//============================================================================
procedure SavePatch;
var
  OutputStream: TFileStream;
  OutputPath: string;
begin
  AddMessage('Finalizing patch masters');
  CleanMasters(PatchFile);
  AddMessage('Cleaned patch masters');
  SortMasters(PatchFile);
  AddMessage('Sorted patch masters');
  OutputPath := wbDataPath + PATCH_FILE_NAME;
  OutputStream := TFileStream.Create(OutputPath, fmCreate);
  try
    // xEdit's bundled SaveAs script leaves reset-modified disabled because
    // resetting after structural array edits does not work reliably.
    FileWriteToStream(PatchFile, OutputStream, False);
  finally
    OutputStream.Free;
  end;
  AddMessage('Wrote ' + OutputPath);
end;

//============================================================================
function Initialize: Integer;
begin
  Result := 1;
  try
    NaturaFile := FindLoadedFile(NATURA_FILE_NAME);
    Require(Assigned(NaturaFile), NATURA_FILE_NAME + ' is not loaded');

    PatchFile := AddNewFileName(PATCH_FILE_NAME);
    Require(Assigned(PatchFile), 'Could not create ' + PATCH_FILE_NAME);
    AddMasterIfMissing(PatchFile, 'Skyrim.esm', True);
    AddMasterIfMissing(PatchFile, 'Update.esm', True);
    AddMasterIfMissing(PatchFile, 'Dawnguard.esm', True);
    AddMasterIfMissing(PatchFile, 'Dragonborn.esm', True);
    AddMasterIfMissing(PatchFile, NATURA_FILE_NAME, True);
    SetHeaderMetadata;

    PatchAspectOfFury;
    PatchWildnessRecord($04000BC7, 'NAT_Wildness', 'SPEL');
    PatchWildnessRecord($04000C00, 'NAT_WildnessScroll', 'SCRL');

    RemoveKeywordAt($04000952, 'NAT_CallAnimalDeerSummon', 'NPC_', 2, $01002F95, 3);
    RemoveKeywordAt($04000953, 'NAT_CallAnimalDeerValeSummon', 'NPC_', 2, $01002F95, 3);
    RemoveKeywordAt($04000F82, 'NAT_AntlersCirclet', 'ARMO', 4, $01002ED8, 5);

    SavePatch;
    AddMessage('Natura VR compatibility patch build completed successfully.');
    Result := 0;
  except
    on E: Exception do begin
      AddMessage('NATURA VR BUILD FAILED: ' + E.Message);
      Result := 1;
    end;
  end;
end;

end.
