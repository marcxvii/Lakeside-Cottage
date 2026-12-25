#pragma once

#include "CoreMinimal.h"
#include "Core/LakesideSaveGame.h"
#include "Core/LakesideTimeOfDaySubsystem.h"
#include "GameFramework/HUD.h"
#include "Renovation/LakesideRenovationTypes.h"
#include "LakesideHUD.generated.h"

class UAudioComponent;
class USoundWaveProcedural;
class SWidget;
class STextBlock;
class SBorder;
class SBox;
class SVerticalBox;
class ALakesideCharacter;
class ULakesideCommissionSubsystem;
class ULakesideInteractComponent;
class ULakesideRenovationSubsystem;
class ULakesideSaveGameSubsystem;
class ULakesideWalletSubsystem;
struct FSlateBrush;

/**
 * Graphical Slate HUD:
 * - Minimal center reticle + short action prompt
 * - WoW-style collapsible quest tracker (toggle with L) showing pending and completed items
 * - Framed smartphone UI (M) with chat bubbles, task checklist, and furniture preview tabs
 * - Framed Lakeside OS desktop UI (F in study) with clickable sidebar: mail, commissions, shop, finance, display, saves
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideHUD : public AHUD
{
	GENERATED_BODY()

public:
	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void DismissOpeningIntro();

	void AdvanceOpeningIntro();
	bool AnswerArrivalCall();
	bool IsArrivalCallRinging() const { return bArrivalCallRinging; }
	int32 GetOpeningPage() const { return OpeningPage; }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void ToggleDevice(bool bComputer);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void CloseDevice();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void Respond();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void SwitchList();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void ToggleQuestTracker();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void SetQuestTrackerExpanded(bool bExpanded);

	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	bool IsQuestTrackerExpanded() const { return bQuestTrackerExpanded; }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void SetOsPage(int32 PageIndex);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void SetPhoneTab(int32 TabIndex);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void SetShowShed(bool bShed);

	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	bool IsDeviceOpen() const { return bDeviceOpen; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	bool IsDesktopOpen() const { return bDeviceOpen && bDesktop; }

	/** Lakeside OS saves page actions. Delete always takes two clicks. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void RequestNewSaveSlot();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void ConfirmNewSaveSlot();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void SwitchSaveSlot(const FString& SlotName);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void RequestDeleteSaveSlot(const FString& SlotName);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void ConfirmDeleteSaveSlot(const FString& SlotName);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void CancelSaveSlotAction();

	/** Lakeside OS page: 0 mail, 1 commission, 2 furniture shop, 3 finance, 4 display settings, 5 saves. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	int32 GetOsPageIndex() const { return OsPage; }

	/** Phone tab: 0 messages, 1 tasks, 2 furniture preview. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	int32 GetPhoneTabIndex() const { return PhoneTab; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	bool IsOpeningIntroVisible() const { return bOpeningIntroActive; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	bool IsShowingShedList() const { return bShowShed; }

	/** Runtime HUD visibility getters (used to verify device overlays hide world prompts). */
	bool IsContextPromptVisible() const;
	bool IsToolPromptVisible() const;
	bool IsReticleVisible() const;
	bool IsQuestTrackerVisible() const;
	FText GetToolPromptText() const;
	TSharedPtr<SWidget> GetRootWidget() const { return RootOverlay; }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void ShowNote(const FText& Text, float DurationSeconds = 4.5f);

	/** Shared current commission action for tracker and device views. */
	FString GetCommissionNextAction(bool bComputer = false) const;

protected:
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;
	virtual void Tick(float DeltaSeconds) override;

private:
	struct FChatLine
	{
		bool bFromPlayer = false;
		FString Text;
	};

	void InitBrushes();
	void TryBindToPawn();
	void RefreshGuide();
	void RefreshToolPrompt();
	void RebuildQuestTracker();
	void RebuildDeviceView();
	TSharedRef<SWidget> BuildPhoneView();
	TSharedRef<SWidget> BuildDesktopView();
	TSharedRef<SWidget> BuildObjectiveRow(const FString& Text, const FString& Hint, bool bDone, bool bShowHint, float WrapWidth);
	TSharedRef<SWidget> BuildProgressBar(float Fraction, const FLinearColor& FillColor, float Height = 6.0f);
	TSharedRef<SWidget> BuildPillBadge(const FString& Text, const FLinearColor& BgColor, const FLinearColor& TextColor, int32 FontSize = 11);
	TSharedRef<SWidget> BuildActionButton(const FString& Text, const FLinearColor& BgColor, const FLinearColor& TextColor, TFunction<void()> OnClick, int32 FontSize = 13, FMargin Padding = FMargin(14.0f, 8.0f));
	bool NearComputer() const;

	void BuildSlateHUD();
	void RemoveSlateHUD();
	void FocusGameViewport();
	void RefreshHudChromeVisibility();
	bool IsCommissionAcceptedOrDelivered() const;
	ELakesideCommissionState GetCommissionState() const;
	ELakesideCommissionState GetPierCommissionState() const;
	ELakesideCommissionState GetLakeHouse2CommissionState() const;
	ELakesideCommissionState GetWestStudioCommissionState() const;
	int32 GetWalletBalance() const;
	int32 GetToolLevel() const;
	int32 GetOwnedFurnitureCount() const;
	FText GetCurrentTimePresetName() const;
	void AppendChat(bool bFromPlayer, const FString& Line);
	void SeedConversationFromCommission();
	void CheckArrivalLandmarks();
	void HideNote();
	void HideTimeBadge();
	void StartArrivalCall();
	void FinishMissedCall();
	void AdvanceCallDialogue();
	void StopRingtone();
	void PlayRingtone();
	FText GetOpeningPageText() const;

	UFUNCTION()
	void HandlePromptChanged(bool bHasPrompt, FText PromptText);

	UFUNCTION()
	void HandleTimePresetChanged(ELakesideTimePreset NewPreset, FText DisplayName);

	UFUNCTION()
	void HandleDisplaySettingsChanged(float BrightnessOffsetEV, float ContrastScale);

	UFUNCTION()
	void HandleToolChanged(ELakesideTool NewTool, FText DetailText);

	UFUNCTION()
	void HandleRenovationStatsChanged(const FLakesideRenovationStats& Stats);

	UFUNCTION()
	void HandleRenovationToast(FText Message, float DurationSeconds);

	UFUNCTION()
	void HandleBalanceChanged(int32 NewBalance);

	UFUNCTION()
	void HandleCommissionStateChanged(ELakesideCommissionState NewState);

	UFUNCTION()
	void HandleCommissionByIdChanged(FName CommissionId, ELakesideCommissionState NewState);

	// Owned rounded Slate brushes (kept alive for the lifetime of the HUD)
	TSharedPtr<FSlateBrush> BrushGlassDark;
	TSharedPtr<FSlateBrush> BrushGlassCard;
	TSharedPtr<FSlateBrush> BrushPhoneFrame;
	TSharedPtr<FSlateBrush> BrushPhoneScreen;
	TSharedPtr<FSlateBrush> BrushDesktopFrame;
	TSharedPtr<FSlateBrush> BrushDesktopSidebar;
	TSharedPtr<FSlateBrush> BrushDesktopCard;
	TSharedPtr<FSlateBrush> BrushPillAmber;
	TSharedPtr<FSlateBrush> BrushPillMint;
	TSharedPtr<FSlateBrush> BrushPillSky;
	TSharedPtr<FSlateBrush> BrushPillNeutral;
	TSharedPtr<FSlateBrush> BrushButtonPrimary;
	TSharedPtr<FSlateBrush> BrushButtonSubtle;
	TSharedPtr<FSlateBrush> BrushCheckPending;
	TSharedPtr<FSlateBrush> BrushCheckDone;
	TSharedPtr<FSlateBrush> BrushProgressTrack;
	TSharedPtr<FSlateBrush> BrushProgressFill;
	TSharedPtr<FSlateBrush> BrushChatLaoGu;
	TSharedPtr<FSlateBrush> BrushChatPlayer;
	TSharedPtr<FSlateBrush> BrushAvatarCircle;
	TSharedPtr<FSlateBrush> BrushDotSolid;

	TSharedPtr<SWidget> RootOverlay;
	TSharedPtr<SWidget> ReticleWidget;
	TSharedPtr<SBorder> PromptPill;
	TSharedPtr<STextBlock> PromptLabel;

	TSharedPtr<SBorder> ToolPill;
	TSharedPtr<STextBlock> ToolLabel;

	TSharedPtr<SBox> QuestTrackerContainer;
	TSharedPtr<SBorder> DeviceOverlay;
	TSharedPtr<SBox> DeviceContentSlot;

	TSharedPtr<SBorder> IntroCurtain;
	TSharedPtr<STextBlock> IntroBody;
	TSharedPtr<SBorder> CallCard;
	TSharedPtr<STextBlock> CallLabel;
	TSharedPtr<SBorder> NoteCard;
	TSharedPtr<STextBlock> NoteLabel;
	TSharedPtr<SBorder> TimeBadge;
	TSharedPtr<STextBlock> TimeBadgeLabel;

	bool bDeviceOpen = false;
	bool bDesktop = false;
	bool bHasContextPrompt = false;
	bool bShowToolPrompt = false;
	ELakesideTool LastToolPromptTool = ELakesideTool::Hand;
	bool bQuestTrackerExpanded = true;
	int32 OsPage = 0;
	int32 PhoneTab = 0;
	bool bPendingNewSaveSlot = false;
	FString PendingDeleteSaveSlot;
	TArray<FChatLine> ChatLines;
	bool bReplied = false;
	bool bSeededCommissionConversation = false;
	bool bNearDesk = false;
	bool bAtShed = false;
	bool bShowShed = false;

	TWeakObjectPtr<ALakesideCharacter> BoundCharacter;
	TWeakObjectPtr<ULakesideInteractComponent> BoundInteractComp;
	TWeakObjectPtr<ULakesideTimeOfDaySubsystem> BoundTimeSubsystem;
	TWeakObjectPtr<ULakesideRenovationSubsystem> BoundRenovationSubsystem;
	TWeakObjectPtr<ULakesideWalletSubsystem> BoundWalletSubsystem;
	TWeakObjectPtr<ULakesideCommissionSubsystem> BoundCommissionSubsystem;
	TWeakObjectPtr<ULakesideSaveGameSubsystem> BoundSaveSubsystem;

	FTimerHandle BindRetryTimer;
	FTimerHandle CallTimer;
	FTimerHandle RingtoneTimer;
	UPROPERTY()
	TObjectPtr<USoundWaveProcedural> RingtoneWave;
	UPROPERTY()
	TObjectPtr<UAudioComponent> RingtoneAudio;
	int32 OpeningPage = 0;
	int32 CallLine = 0;
	bool bArrivalCallRinging = false;
	bool bArrivalCallActive = false;
	double WalkStartedAt = 0;
	FTimerHandle NoteTimer;
	FTimerHandle TimeBadgeTimer;
	FTimerHandle LandmarkTimer;

	bool bOpeningIntroActive = false;
	bool bOpeningIntroFinished = false;
	bool bSentCoastNote = false;
	bool bSentRevealNote = false;
	bool bSentPorchNote = false;
};
