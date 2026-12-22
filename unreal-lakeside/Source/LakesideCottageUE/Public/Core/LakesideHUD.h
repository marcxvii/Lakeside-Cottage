#pragma once

#include "CoreMinimal.h"
#include "Core/LakesideSaveGame.h"
#include "Core/LakesideTimeOfDaySubsystem.h"
#include "GameFramework/HUD.h"
#include "Renovation/LakesideRenovationTypes.h"
#include "LakesideHUD.generated.h"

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

/**
 * Minimal Slate-based HUD:
 * - Center micro-dot + short action prompt (delegate-driven from ULakesideInteractComponent)
 * - Opening 3-line black-card text fade-in on new coastal arrival
 * - Subtle transient note for Lao Gu trail SMS and time-of-day cycling
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideHUD : public AHUD
{
	GENERATED_BODY()

public:
	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void DismissOpeningIntro();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void ToggleDevice(bool bComputer);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void CloseDevice();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void Respond();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void SwitchList();

	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	bool IsDeviceOpen() const { return bDeviceOpen; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	bool IsDesktopOpen() const { return bDeviceOpen && bDesktop; }

	/** Lakeside OS page: 0 mail, 1 commission, 2 furniture shop, 3 finance. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	int32 GetOsPageIndex() const { return OsPage; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|HUD")
	bool IsOpeningIntroVisible() const { return bOpeningIntroActive; }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|HUD")
	void ShowNote(const FText& Text, float DurationSeconds = 4.5f);

protected:
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

private:
	void TryBindToPawn();
	void RefreshGuide();
	bool NearComputer() const;
	TSharedPtr<SBorder> Device;
	TSharedPtr<SBox> DeviceBox;
	TSharedPtr<SVerticalBox> SidebarBox;
	TArray<TSharedPtr<STextBlock>> OsPageLabels;
	TSharedPtr<STextBlock> Messages;
	TSharedPtr<STextBlock> Checklist;
	TSharedPtr<STextBlock> DeviceTitle;
	TSharedPtr<STextBlock> DeviceHint;
	bool bDeviceOpen = false;
	bool bDesktop = false;
	int32 OsPage = 0;
	FString Conversation = TEXT("下飞机了吧？顺着岸边的灯往松林里走。");
	bool bReplied = false;
	bool bSeededCommissionConversation = false;
	bool bNearDesk = false;
	bool bAtShed = false;
	bool bShowShed = false;
	void BuildSlateHUD();
	void RemoveSlateHUD();
	bool IsCommissionAcceptedOrDelivered() const;
	ELakesideCommissionState GetCommissionState() const;
	int32 GetWalletBalance() const;
	int32 GetToolLevel() const;
	int32 GetOwnedFurnitureCount() const;
	void SeedConversationFromCommission();
	void CheckArrivalLandmarks();
	void HideNote();
	void HideTimeBadge();
	void AutoDismissIntro();

	UFUNCTION()
	void HandlePromptChanged(bool bHasPrompt, FText PromptText);

	UFUNCTION()
	void HandleTimePresetChanged(ELakesideTimePreset NewPreset, FText DisplayName);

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

	TSharedPtr<SWidget> RootOverlay;
	TSharedPtr<SBorder> PromptPill;
	TSharedPtr<STextBlock> PromptLabel;

	TSharedPtr<SBorder> ToolPill;
	TSharedPtr<STextBlock> ToolLabel;
	TSharedPtr<SBorder> ProgressCard;
	TSharedPtr<STextBlock> ProgressLabel;

	TSharedPtr<SBorder> IntroCurtain;
	TSharedPtr<SBorder> NoteCard;
	TSharedPtr<STextBlock> NoteLabel;
	TSharedPtr<SBorder> TimeBadge;
	TSharedPtr<STextBlock> TimeBadgeLabel;

	TWeakObjectPtr<ALakesideCharacter> BoundCharacter;
	TWeakObjectPtr<ULakesideInteractComponent> BoundInteractComp;
	TWeakObjectPtr<ULakesideTimeOfDaySubsystem> BoundTimeSubsystem;
	TWeakObjectPtr<ULakesideRenovationSubsystem> BoundRenovationSubsystem;
	TWeakObjectPtr<ULakesideWalletSubsystem> BoundWalletSubsystem;
	TWeakObjectPtr<ULakesideCommissionSubsystem> BoundCommissionSubsystem;
	TWeakObjectPtr<ULakesideSaveGameSubsystem> BoundSaveSubsystem;

	FTimerHandle BindRetryTimer;
	FTimerHandle IntroTimer;
	FTimerHandle NoteTimer;
	FTimerHandle TimeBadgeTimer;
	FTimerHandle LandmarkTimer;

	bool bOpeningIntroActive = false;
	bool bOpeningIntroFinished = false;
	bool bSentCoastNote = false;
	bool bSentRevealNote = false;
	bool bSentPorchNote = false;
};
