#include "Core/LakesideHUD.h"
#include "Core/LakesideAudioSubsystem.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "Economy/LakesideCommissionSubsystem.h"
#include "Economy/LakesideWalletSubsystem.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/PlayerController.h"
#include "Player/LakesideCharacter.h"
#include "Player/LakesideInteractComponent.h"
#include "Renovation/LakesideRenovationSubsystem.h"
#include "Styling/CoreStyle.h"
#include "TimerManager.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/Layout/SScaleBox.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"

void ALakesideHUD::BeginPlay()
{
	Super::BeginPlay();
	BuildSlateHUD();
	TryBindToPawn();

	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}

	if (!BoundInteractComp.IsValid())
	{
		World->GetTimerManager().SetTimer(
			BindRetryTimer, this, &ALakesideHUD::TryBindToPawn, 0.2f, true);
	}

	if (ULakesideTimeOfDaySubsystem* TimeSub = World->GetSubsystem<ULakesideTimeOfDaySubsystem>())
	{
		BoundTimeSubsystem = TimeSub;
		TimeSub->OnTimePresetChanged.AddUniqueDynamic(this, &ALakesideHUD::HandleTimePresetChanged);
	}

	if (ULakesideRenovationSubsystem* RenoSub = World->GetSubsystem<ULakesideRenovationSubsystem>())
	{
		BoundRenovationSubsystem = RenoSub;
		RenoSub->OnStatsChanged.AddUniqueDynamic(this, &ALakesideHUD::HandleRenovationStatsChanged);
		RenoSub->OnToast.AddUniqueDynamic(this, &ALakesideHUD::HandleRenovationToast);
		HandleRenovationStatsChanged(RenoSub->GetStats());
	}

	if (ULakesideWalletSubsystem* WalletSub = World->GetSubsystem<ULakesideWalletSubsystem>())
	{
		BoundWalletSubsystem = WalletSub;
		WalletSub->OnBalanceChanged.AddUniqueDynamic(this, &ALakesideHUD::HandleBalanceChanged);
	}

	if (ULakesideCommissionSubsystem* CommissionSub = World->GetSubsystem<ULakesideCommissionSubsystem>())
	{
		BoundCommissionSubsystem = CommissionSub;
		CommissionSub->OnCommissionStateChanged.AddUniqueDynamic(this, &ALakesideHUD::HandleCommissionStateChanged);
		SeedConversationFromCommission();
	}

	if (ULakesideSaveGameSubsystem* SaveSub = World->GetSubsystem<ULakesideSaveGameSubsystem>())
	{
		BoundSaveSubsystem = SaveSub;
	}

	// Opening curtain is started in TryBindToPawn() once the pawn is guaranteed valid,
	// so movement/look/gravity lock cleanly from the very first frame.
	World->GetTimerManager().SetTimer(
		LandmarkTimer, this, &ALakesideHUD::CheckArrivalLandmarks, 0.75f, true);
}

void ALakesideHUD::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	if (UWorld* World = GetWorld())
	{
		World->GetTimerManager().ClearTimer(BindRetryTimer);
		World->GetTimerManager().ClearTimer(IntroTimer);
		World->GetTimerManager().ClearTimer(NoteTimer);
		World->GetTimerManager().ClearTimer(TimeBadgeTimer);
		World->GetTimerManager().ClearTimer(LandmarkTimer);
	}

	if (ULakesideInteractComponent* Comp = BoundInteractComp.Get())
	{
		Comp->OnPromptChanged.RemoveDynamic(this, &ALakesideHUD::HandlePromptChanged);
	}
	BoundInteractComp.Reset();

	if (ULakesideTimeOfDaySubsystem* TimeSub = BoundTimeSubsystem.Get())
	{
		TimeSub->OnTimePresetChanged.RemoveDynamic(this, &ALakesideHUD::HandleTimePresetChanged);
	}
	BoundTimeSubsystem.Reset();

	if (ULakesideRenovationSubsystem* RenoSub = BoundRenovationSubsystem.Get())
	{
		RenoSub->OnStatsChanged.RemoveDynamic(this, &ALakesideHUD::HandleRenovationStatsChanged);
		RenoSub->OnToast.RemoveDynamic(this, &ALakesideHUD::HandleRenovationToast);
	}
	BoundRenovationSubsystem.Reset();

	if (ULakesideWalletSubsystem* WalletSub = BoundWalletSubsystem.Get())
	{
		WalletSub->OnBalanceChanged.RemoveDynamic(this, &ALakesideHUD::HandleBalanceChanged);
	}
	BoundWalletSubsystem.Reset();

	if (ULakesideCommissionSubsystem* CommissionSub = BoundCommissionSubsystem.Get())
	{
		CommissionSub->OnCommissionStateChanged.RemoveDynamic(this, &ALakesideHUD::HandleCommissionStateChanged);
	}
	BoundCommissionSubsystem.Reset();
	BoundSaveSubsystem.Reset();

	if (ALakesideCharacter* Char = BoundCharacter.Get())
	{
		Char->OnToolChanged.RemoveDynamic(this, &ALakesideHUD::HandleToolChanged);
	}
	BoundCharacter.Reset();

	if (bDeviceOpen)
	{
		if (APlayerController* PC = GetOwningPlayerController())
		{
			PC->SetIgnoreMoveInput(false);
			PC->SetIgnoreLookInput(false);
		}
	}
	if (bOpeningIntroActive)
	{
		bOpeningIntroActive = false;
		if (APlayerController* PC = GetOwningPlayerController())
		{
			if (ALakesideCharacter* Char = Cast<ALakesideCharacter>(PC->GetPawn()))
			{
				Char->SetOpeningIntroLocked(false);
			}
		}
	}

	RemoveSlateHUD();
	Super::EndPlay(EndPlayReason);
}

void ALakesideHUD::DismissOpeningIntro()
{
	if (!bOpeningIntroActive)
	{
		return;
	}
	bOpeningIntroActive = false;
	bOpeningIntroFinished = true;
	if (IntroCurtain.IsValid())
	{
		IntroCurtain->SetVisibility(EVisibility::Collapsed);
	}
	if (APlayerController* PC = GetOwningPlayerController())
	{
		if (ALakesideCharacter* Char = Cast<ALakesideCharacter>(PC->GetPawn()))
		{
			Char->SetOpeningIntroLocked(false);
		}
	}
	if (UWorld* World = GetWorld())
	{
		World->GetTimerManager().ClearTimer(IntroTimer);
	}
	if (!bSentCoastNote)
	{
		bSentCoastNote = true;
		RefreshGuide();
		ShowNote(FText::FromString(TEXT("老顾发来一条短信，按 M 查看")), 6.0f);
	}
}

void ALakesideHUD::AutoDismissIntro()
{
	DismissOpeningIntro();
}

void ALakesideHUD::ShowNote(const FText& Text, float DurationSeconds)
{
	if (!NoteCard.IsValid() || !NoteLabel.IsValid())
	{
		return;
	}
	NoteLabel->SetText(Text);
	NoteCard->SetVisibility(EVisibility::HitTestInvisible);

	if (UWorld* World = GetWorld())
	{
		World->GetTimerManager().ClearTimer(NoteTimer);
		World->GetTimerManager().SetTimer(
			NoteTimer, this, &ALakesideHUD::HideNote, FMath::Max(1.5f, DurationSeconds), false);
	}
}

void ALakesideHUD::HideNote()
{
	if (NoteCard.IsValid())
	{
		NoteCard->SetVisibility(EVisibility::Collapsed);
	}
}

void ALakesideHUD::HideTimeBadge()
{
	if (TimeBadge.IsValid())
	{
		TimeBadge->SetVisibility(EVisibility::Collapsed);
	}
}

void ALakesideHUD::CheckArrivalLandmarks()
{
	if (bOpeningIntroActive)
	{
		return;
	}

	APlayerController* PC = GetOwningPlayerController();
	APawn* Pawn = PC ? PC->GetPawn() : nullptr;
	if (!IsValid(Pawn))
	{
		return;
	}

	const FVector Loc = Pawn->GetActorLocation();
	const bool bDesk = NearComputer();
	const bool bShed = FVector::Dist2D(Loc, FVector(-2600,6200,0)) < 650;
	if (bNearDesk != bDesk || bAtShed != bShed)
	{
		bNearDesk = bDesk;
		bAtShed = bShed;
		RefreshGuide();
	}

	if (!bSentCoastNote && Loc.X < -10000.0f)
	{
		bSentCoastNote = true;
		RefreshGuide();
		ShowNote(FText::FromString(TEXT("老顾发来一条短信，按 M 查看")), 6.0f);
		return;
	}

	if (!bSentPorchNote && !bSentRevealNote && Loc.X > -6500.0f && Loc.X < -3200.0f && FMath::Abs(Loc.Y) < 5500.0f)
	{
		bSentRevealNote = true;
		Conversation += TEXT("\n过了木桥就往坡下走，湖边那栋就是。");
		RefreshGuide();
		ShowNote(FText::FromString(TEXT("老顾发来了去小屋的路线")), 5.5f);
		return;
	}

	if (!bSentPorchNote && Loc.Size2D() < 1100.0f)
	{
		bSentPorchNote = true;
		Conversation += TEXT("\n屋里有几个旧箱子，扔进餐桌旁的筐里就行。拖把和锤子都给你留了。");
		RefreshGuide();
		ShowNote(FText::FromString(TEXT("老顾发来了收拾小屋的清单")), 5.5f);
	}
}

void ALakesideHUD::TryBindToPawn()
{
	APlayerController* PC = GetOwningPlayerController();
	ALakesideCharacter* Char = PC ? Cast<ALakesideCharacter>(PC->GetPawn()) : nullptr;
	if (!IsValid(Char))
	{
		return;
	}

	ULakesideInteractComponent* InteractComp = Char->GetInteractComponent();
	if (!IsValid(InteractComp))
	{
		return;
	}

	if (BoundInteractComp.Get() == InteractComp)
	{
		return;
	}

	if (ULakesideInteractComponent* OldComp = BoundInteractComp.Get())
	{
		OldComp->OnPromptChanged.RemoveDynamic(this, &ALakesideHUD::HandlePromptChanged);
	}

	BoundInteractComp = InteractComp;
	InteractComp->OnPromptChanged.AddUniqueDynamic(this, &ALakesideHUD::HandlePromptChanged);
	HandlePromptChanged(!InteractComp->GetFocusedPrompt().IsEmpty(), InteractComp->GetFocusedPrompt());

	if (ALakesideCharacter* OldChar = BoundCharacter.Get())
	{
		OldChar->OnToolChanged.RemoveDynamic(this, &ALakesideHUD::HandleToolChanged);
	}
	BoundCharacter = Char;
	Char->OnToolChanged.AddUniqueDynamic(this, &ALakesideHUD::HandleToolChanged);
	HandleToolChanged(Char->GetCurrentTool(), Char->GetToolDetailText());

	if (UWorld* World = GetWorld())
	{
		World->GetTimerManager().ClearTimer(BindRetryTimer);

		if (!bOpeningIntroFinished && !bOpeningIntroActive && Char->GetActorLocation().X < -10000.0f)
		{
			bOpeningIntroActive = true;
			Char->SetOpeningIntroLocked(true);
			if (IntroCurtain.IsValid())
			{
				IntroCurtain->SetVisibility(EVisibility::Visible);
			}
			World->GetTimerManager().SetTimer(
				IntroTimer, this, &ALakesideHUD::AutoDismissIntro, 5.5f, false);
		}
	}
}

void ALakesideHUD::BuildSlateHUD()
{
	UWorld* World = GetWorld();
	UGameViewportClient* Viewport = World ? World->GetGameViewport() : nullptr;
	if (!Viewport || RootOverlay.IsValid())
	{
		return;
	}

	OsPageLabels.SetNum(4);

	RootOverlay = SNew(SOverlay)
		+ SOverlay::Slot()
		.HAlign(HAlign_Center)
		.VAlign(VAlign_Center)
		[
			SNew(SBox)
			.WidthOverride(4.0f)
			.HeightOverride(4.0f)
			[
				SNew(SBorder)
				.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
				.BorderBackgroundColor(FLinearColor(1.0f, 1.0f, 1.0f, 0.72f))
			]
		]
		+ SOverlay::Slot()
		.HAlign(HAlign_Center)
		.VAlign(VAlign_Center)
		.Padding(FMargin(0.0f, 64.0f, 0.0f, 0.0f))
		[
			SAssignNew(PromptPill, SBorder)
			.Visibility(EVisibility::Collapsed)
			.Padding(FMargin(14.0f, 7.0f))
			.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
			.BorderBackgroundColor(FLinearColor(0.05f, 0.06f, 0.08f, 0.68f))
			[
				SAssignNew(PromptLabel, STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 15))
				.ColorAndOpacity(FSlateColor(FLinearColor(0.96f, 0.96f, 0.94f, 1.0f)))
				.Text(FText::GetEmpty())
			]
		]
		+ SOverlay::Slot()
		.HAlign(HAlign_Center)
		.VAlign(VAlign_Bottom)
		.Padding(FMargin(0.0f, 0.0f, 0.0f, 34.0f))
		[
			SAssignNew(ToolPill, SBorder)
			.Visibility(EVisibility::Collapsed)
			.Padding(FMargin(16.0f, 8.0f))
			.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
			.BorderBackgroundColor(FLinearColor(0.04f, 0.05f, 0.07f, 0.72f))
			[
				SAssignNew(ToolLabel, STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 14))
				.ColorAndOpacity(FSlateColor(FLinearColor(0.96f, 0.95f, 0.91f, 1.0f)))
				.Text(FText::GetEmpty())
			]
		]
		+ SOverlay::Slot()
		.HAlign(HAlign_Right)
		.VAlign(VAlign_Top)
		.Padding(FMargin(0.0f, 28.0f, 32.0f, 0.0f))
		[
			SAssignNew(ProgressCard, SBorder)
			.Visibility(EVisibility::Collapsed)
			.Padding(FMargin(14.0f, 8.0f))
			.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
			.BorderBackgroundColor(FLinearColor(0.04f, 0.05f, 0.07f, 0.62f))
			[
				SAssignNew(ProgressLabel, STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 14))
				.ColorAndOpacity(FSlateColor(FLinearColor(0.95f, 0.94f, 0.90f, 1.0f)))
				.Text(FText::GetEmpty())
			]
		]
		+ SOverlay::Slot()
		.HAlign(HAlign_Left)
		.VAlign(VAlign_Bottom)
		.Padding(FMargin(32.0f, 0.0f, 0.0f, 32.0f))
		[
			SAssignNew(NoteCard, SBorder)
			.Visibility(EVisibility::Collapsed)
			.Padding(FMargin(16.0f, 10.0f))
			.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
			.BorderBackgroundColor(FLinearColor(0.04f, 0.05f, 0.07f, 0.72f))
			[
				SAssignNew(NoteLabel, STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 15))
				.ColorAndOpacity(FSlateColor(FLinearColor(0.95f, 0.94f, 0.90f, 1.0f)))
				.Text(FText::GetEmpty())
			]
		]
		+ SOverlay::Slot()
		.HAlign(HAlign_Right)
		.VAlign(VAlign_Bottom)
		.Padding(FMargin(0.0f, 0.0f, 32.0f, 32.0f))
		[
			SAssignNew(TimeBadge, SBorder)
			.Visibility(EVisibility::Collapsed)
			.Padding(FMargin(12.0f, 6.0f))
			.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
			.BorderBackgroundColor(FLinearColor(0.04f, 0.05f, 0.07f, 0.64f))
			[
				SAssignNew(TimeBadgeLabel, STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 14))
				.ColorAndOpacity(FSlateColor(FLinearColor(0.95f, 0.94f, 0.90f, 1.0f)))
				.Text(FText::GetEmpty())
			]
		]
		+ SOverlay::Slot()
		.HAlign(HAlign_Fill)
		.VAlign(VAlign_Fill)
		[
			SAssignNew(Device, SBorder)
			.Visibility(EVisibility::Collapsed)
			.HAlign(HAlign_Center).VAlign(VAlign_Center)
			.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
			.BorderBackgroundColor(FLinearColor(0.005f,0.012f,0.016f,0.58f))
			[
				SNew(SScaleBox).Stretch(EStretch::ScaleToFit).StretchDirection(EStretchDirection::DownOnly)
				[
				SAssignNew(DeviceBox, SBox).WidthOverride(420.0f)
				[
				SNew(SBorder).Padding(24)
				.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
				.BorderBackgroundColor(FLinearColor(0.017f,0.038f,0.044f,0.98f))
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 20.0f, 0.0f)
					[
						SAssignNew(SidebarBox, SVerticalBox)
						.Visibility(EVisibility::Collapsed)
						+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
						[ SAssignNew(OsPageLabels[0], STextBlock).Font(FCoreStyle::GetDefaultFontStyle("Regular",15)).Text(FText::FromString(TEXT("邮件"))) ]
						+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
						[ SAssignNew(OsPageLabels[1], STextBlock).Font(FCoreStyle::GetDefaultFontStyle("Regular",15)).Text(FText::FromString(TEXT("委托"))) ]
						+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
						[ SAssignNew(OsPageLabels[2], STextBlock).Font(FCoreStyle::GetDefaultFontStyle("Regular",15)).Text(FText::FromString(TEXT("家居商城"))) ]
						+ SVerticalBox::Slot().AutoHeight()
						[ SAssignNew(OsPageLabels[3], STextBlock).Font(FCoreStyle::GetDefaultFontStyle("Regular",15)).Text(FText::FromString(TEXT("财务"))) ]
					]
					+ SHorizontalBox::Slot().FillWidth(1.0f)
					[
						SNew(SVerticalBox)
						+ SVerticalBox::Slot().AutoHeight()
						[ SAssignNew(DeviceTitle,STextBlock).Font(FCoreStyle::GetDefaultFontStyle("Bold",20))
							.ColorAndOpacity(FLinearColor(.64f,.89f,.77f)) ]
						+ SVerticalBox::Slot().AutoHeight().Padding(0,14)
						[ SAssignNew(Messages,STextBlock).Font(FCoreStyle::GetDefaultFontStyle("Regular",14)).WrapTextAt(520).LineHeightPercentage(1.12f) ]
						+ SVerticalBox::Slot().AutoHeight()
						[ SAssignNew(Checklist,STextBlock).LineHeightPercentage(1.18f).Font(FCoreStyle::GetDefaultFontStyle("Regular",13)) ]
						+ SVerticalBox::Slot().AutoHeight().Padding(0,14,0,0)
						[ SAssignNew(DeviceHint,STextBlock).Font(FCoreStyle::GetDefaultFontStyle("Regular",14))
							.ColorAndOpacity(FLinearColor(.96f,.75f,.46f)) ]
					]
				]
				]
				]
			]
		]
		+ SOverlay::Slot()
		[
			SAssignNew(IntroCurtain, SBorder)
			.Visibility(EVisibility::Collapsed)
			.HAlign(HAlign_Center)
			.VAlign(VAlign_Center)
			.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
			.BorderBackgroundColor(FLinearColor(0.0f, 0.0f, 0.0f, 1.0f))
			[
				SNew(SVerticalBox)
				+ SVerticalBox::Slot().AutoHeight().Padding(FMargin(0.0f, 0.0f, 0.0f, 12.0f)).HAlign(HAlign_Center)
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 20))
					.ColorAndOpacity(FSlateColor(FLinearColor(0.92f, 0.91f, 0.87f, 1.0f)))
					.Text(FText::FromString(TEXT("老顾给你留了把钥匙")))
				]
				+ SVerticalBox::Slot().AutoHeight().Padding(FMargin(0.0f, 0.0f, 0.0f, 12.0f)).HAlign(HAlign_Center)
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 20))
					.ColorAndOpacity(FSlateColor(FLinearColor(0.92f, 0.91f, 0.87f, 1.0f)))
					.Text(FText::FromString(TEXT("他那栋空了半年的小屋就在湖边")))
				]
				+ SVerticalBox::Slot().AutoHeight().Padding(FMargin(0.0f, 0.0f, 0.0f, 28.0f)).HAlign(HAlign_Center)
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 20))
					.ColorAndOpacity(FSlateColor(FLinearColor(0.92f, 0.91f, 0.87f, 1.0f)))
					.Text(FText::FromString(TEXT("沿碎石路穿过松林，过了栈桥就能看见湖")))
				]
				+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center)
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
					.ColorAndOpacity(FSlateColor(FLinearColor(0.65f, 0.66f, 0.68f, 1.0f)))
					.Text(FText::FromString(TEXT("按空格或 E 开始")))
				]
			]
		];

	Viewport->AddViewportWidgetContent(RootOverlay.ToSharedRef(), 10);
}

void ALakesideHUD::RemoveSlateHUD()
{
	if (!RootOverlay.IsValid())
	{
		return;
	}

	if (UWorld* World = GetWorld())
	{
		if (UGameViewportClient* Viewport = World->GetGameViewport())
		{
			Viewport->RemoveViewportWidgetContent(RootOverlay.ToSharedRef());
		}
	}
	RootOverlay.Reset();
	PromptPill.Reset();
	PromptLabel.Reset();
	ToolPill.Reset();
	ToolLabel.Reset();
	ProgressCard.Reset();
	ProgressLabel.Reset();
	Device.Reset();
	DeviceBox.Reset();
	SidebarBox.Reset();
	OsPageLabels.Reset();
	DeviceTitle.Reset();
	DeviceHint.Reset();
	Messages.Reset();
	Checklist.Reset();
	IntroCurtain.Reset();
	NoteCard.Reset();
	NoteLabel.Reset();
	TimeBadge.Reset();
	TimeBadgeLabel.Reset();
}

void ALakesideHUD::HandlePromptChanged(bool bHasPrompt, FText PromptText)
{
	if (!PromptPill.IsValid() || !PromptLabel.IsValid())
	{
		return;
	}

	PromptLabel->SetText(PromptText);
	PromptPill->SetVisibility(bHasPrompt ? EVisibility::HitTestInvisible : EVisibility::Collapsed);
}

void ALakesideHUD::HandleTimePresetChanged(ELakesideTimePreset NewPreset, FText DisplayName)
{
	if (!TimeBadge.IsValid() || !TimeBadgeLabel.IsValid())
	{
		return;
	}

	TimeBadgeLabel->SetText(DisplayName);
	TimeBadge->SetVisibility(EVisibility::HitTestInvisible);

	if (UWorld* World = GetWorld())
	{
		World->GetTimerManager().ClearTimer(TimeBadgeTimer);
		World->GetTimerManager().SetTimer(
			TimeBadgeTimer, this, &ALakesideHUD::HideTimeBadge, 2.2f, false);
	}
}

void ALakesideHUD::HandleToolChanged(ELakesideTool NewTool, FText DetailText)
{
	if (!ToolPill.IsValid() || !ToolLabel.IsValid())
	{
		return;
	}
	const bool bShow = (NewTool != ELakesideTool::Hand) && !DetailText.IsEmpty();
	RefreshGuide();
	ToolLabel->SetText(DetailText);
	ToolPill->SetVisibility(bShow ? EVisibility::HitTestInvisible : EVisibility::Collapsed);
}

void ALakesideHUD::HandleRenovationStatsChanged(const FLakesideRenovationStats& Stats)
{
	if (!ProgressCard.IsValid() || !ProgressLabel.IsValid())
	{
		return;
	}
	if (!Stats.HasAnyTargets())
	{
		ProgressCard->SetVisibility(EVisibility::Collapsed);
		return;
	}
	RefreshGuide();
}

ELakesideCommissionState ALakesideHUD::GetCommissionState() const
{
	return BoundCommissionSubsystem.IsValid()
		? BoundCommissionSubsystem.Get()->GetState()
		: ELakesideCommissionState::NotAccepted;
}

bool ALakesideHUD::IsCommissionAcceptedOrDelivered() const
{
	return GetCommissionState() != ELakesideCommissionState::NotAccepted;
}

int32 ALakesideHUD::GetWalletBalance() const
{
	if (BoundWalletSubsystem.IsValid())
	{
		return BoundWalletSubsystem.Get()->GetBalance();
	}
	// Fall back to the save payload (and finally the new-game balance) so the
	// always-visible wallet line never shows a misleading ¥0.
	return BoundSaveSubsystem.IsValid() ? BoundSaveSubsystem.Get()->GetBalance() : 160;
}

int32 ALakesideHUD::GetToolLevel() const
{
	return BoundSaveSubsystem.IsValid() ? BoundSaveSubsystem.Get()->GetToolLevel() : 1;
}

int32 ALakesideHUD::GetOwnedFurnitureCount() const
{
	return BoundSaveSubsystem.IsValid() ? BoundSaveSubsystem.Get()->GetFurnitureRecords().Num() : 0;
}

void ALakesideHUD::SeedConversationFromCommission()
{
	if (bSeededCommissionConversation)
	{
		return;
	}
	const ELakesideCommissionState State = GetCommissionState();
	if (State == ELakesideCommissionState::NotAccepted)
	{
		return;
	}
	bSeededCommissionConversation = true;
	bReplied = true;
	Conversation += TEXT("\n\n我\n棚子的事交给我。\n\n老顾\n谢了！从小屋往湖边的栈桥走，棚子就在岸边。");
	if (State == ELakesideCommissionState::Delivered)
	{
		Conversation += TEXT("\n\n我\n棚屋收拾好了，你过去看看。\n\n老顾\n工钱给你转过去了。湖对面的灯我给你留着。");
	}
}

void ALakesideHUD::HandleBalanceChanged(int32 NewBalance)
{
	if (ALakesideCharacter* Char = BoundCharacter.Get())
	{
		HandleToolChanged(Char->GetCurrentTool(), Char->GetToolDetailText());
	}
	RefreshGuide();
}

void ALakesideHUD::HandleCommissionStateChanged(ELakesideCommissionState NewState)
{
	if (NewState == ELakesideCommissionState::Accepted)
	{
		bSeededCommissionConversation = true;
		bReplied = true;
	}
	else if (NewState == ELakesideCommissionState::Delivered)
	{
		SeedConversationFromCommission();
	}
	RefreshGuide();
}

bool ALakesideHUD::NearComputer() const
{
	const auto* PC = GetOwningPlayerController();
	const APawn* Pawn = PC ? PC->GetPawn() : nullptr;
	if (!Pawn) return false;
	const FVector P = Pawn->GetActorLocation();
	return P.X > 95 && P.X < 400 && P.Y > -132 && P.Y < 170 && P.Z > 35 && P.Z < 250;
}

void ALakesideHUD::ToggleDevice(bool bComputer)
{
	if (bOpeningIntroActive || !Device || (!bDeviceOpen && bComputer && !NearComputer())) return;
	auto* PC = GetOwningPlayerController();
	auto* Player = PC ? Cast<ALakesideCharacter>(PC->GetPawn()) : nullptr;
	if (!Player) return;
	if (bDeviceOpen && bComputer != bDesktop) return;
	if (bDeviceOpen)
	{
		CloseDevice();
		return;
	}
	bDeviceOpen = true;
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayDeviceToggle(true);
		}
	}
	bDesktop = bComputer;
	if (bDesktop)
	{
		OsPage = 0;
	}
	bShowShed = bAtShed;
	HideNote();
	PC->SetIgnoreMoveInput(true);
	PC->SetIgnoreLookInput(true);
	Device->SetVisibility(EVisibility::HitTestInvisible);
	if (DeviceBox.IsValid())
	{
		DeviceBox->SetWidthOverride(bDesktop ? 980.0f : 420.0f);
	}
	if (SidebarBox.IsValid())
	{
		SidebarBox->SetVisibility(bDesktop ? EVisibility::HitTestInvisible : EVisibility::Collapsed);
	}
	RefreshGuide();
}

void ALakesideHUD::CloseDevice()
{
	if (!bDeviceOpen) return;
	bDeviceOpen = false;
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayDeviceToggle(false);
		}
	}
	bDesktop = false;
	if (APlayerController* PC = GetOwningPlayerController())
	{
		PC->SetIgnoreMoveInput(false);
		PC->SetIgnoreLookInput(false);
	}
	if (Device.IsValid())
	{
		Device->SetVisibility(EVisibility::Collapsed);
	}
	RefreshGuide();
}

void ALakesideHUD::SwitchList()
{
	if (!bDeviceOpen) return;
	if (bDesktop)
	{
		OsPage = (OsPage + 1) % 4;
		RefreshGuide();
		return;
	}
	if (!IsCommissionAcceptedOrDelivered() && !bAtShed) return;
	bShowShed = !bShowShed;
	RefreshGuide();
}

void ALakesideHUD::Respond()
{
	if (!bDeviceOpen) return;
	auto* Commission = BoundCommissionSubsystem.Get();
	if (bDesktop)
	{
		if (OsPage != 0) return;
		if (!Commission) return;
		const ELakesideCommissionState State = Commission->GetState();
		if (State == ELakesideCommissionState::NotAccepted)
		{
			if (Commission->AcceptCommission())
			{
				bSeededCommissionConversation = true;
				bReplied = true;
				Conversation += TEXT("\n\n我\n棚子的事交给我。\n\n老顾\n谢了！从小屋往湖边的栈桥走，棚子就在岸边。");
			}
		}
		else if (State == ELakesideCommissionState::Accepted)
		{
			const bool bWasSeeded = bSeededCommissionConversation;
			if (Commission->DeliverCommission())
			{
				// SeedConversationFromCommission() appends the hand-in lines
				// during the state broadcast only when it was not seeded yet;
				// append here only in the already-seeded case to avoid repeats.
				if (bWasSeeded)
				{
					Conversation += TEXT("\n\n我\n棚屋收拾好了，你过去看看。\n\n老顾\n工钱给你转过去了。湖对面的灯我给你留着。");
				}
				bSeededCommissionConversation = true;
			}
		}
	}
	else if (!IsCommissionAcceptedOrDelivered() && !bReplied)
	{
		bReplied = true;
		Conversation += TEXT("\n\n我\n落地了，别惦记。\n\n老顾\n还有件事想请你帮忙，邮件发你了。书房在卧室隔壁。");
	}
	RefreshGuide();
}

void ALakesideHUD::RefreshGuide()
{
	if (!BoundRenovationSubsystem.IsValid())
	{
		if (UWorld* World = GetWorld())
		{
			if (ULakesideRenovationSubsystem* RenoSub = World->GetSubsystem<ULakesideRenovationSubsystem>())
			{
				BoundRenovationSubsystem = RenoSub;
				RenoSub->OnStatsChanged.AddUniqueDynamic(this, &ALakesideHUD::HandleRenovationStatsChanged);
				RenoSub->OnToast.AddUniqueDynamic(this, &ALakesideHUD::HandleRenovationToast);
			}
		}
	}
	auto* Reno = BoundRenovationSubsystem.Get();
	if (!Reno || !ProgressLabel || !Device) return;
	FString Pending, Done, Next, Instruction;
	int32 Remaining = 0;
	const bool bWork = bDesktop || (bDeviceOpen ? bShowShed : bAtShed);
	for (const auto& Task : Reno->GetErrands())
	{
		if (Task.bShed != bWork) continue;
		if (!Task.bDone && Next.IsEmpty())
		{
			Next = Task.Action;
			Instruction = Task.Hint;
		}
		(Task.bDone ? Done : Pending) += TEXT("\n") + Task.Action;
		if (!Task.bDone) ++Remaining;
	}

	const ELakesideCommissionState CommissionState = GetCommissionState();
	const bool bAccepted = CommissionState == ELakesideCommissionState::Accepted;
	const bool bDelivered = CommissionState == ELakesideCommissionState::Delivered;

	FString Guide = TEXT("沿碎石路走到湖边的小屋");
	if (bDelivered && !bDeviceOpen)
	{
		Guide = TEXT("老顾的棚屋已交房\n推窗看湖对岸，灯还亮着");
	}
	else if (bWork || bSentPorchNote)
	{
		Guide = bWork ? TEXT("修整栈桥边的棚屋") : TEXT("收拾小屋");
		if (Remaining)
		{
			if (const ALakesideCharacter* Player = BoundCharacter.Get())
			{
				if (Player->GetHeldTrash())
				{
					Next = TEXT("走到餐桌旁的废料筐前");
					Instruction = TEXT("对准筐按 E 放进去");
				}
				else if (Player->GetCarriedItem())
				{
					Next = TEXT("把柴火架搬到壁炉右边");
					Instruction = TEXT("对准地上的标记按 E 放下");
				}
			}
			Guide += FString::Printf(TEXT("，还剩 %d 件事\n%s\n%s"),Remaining,*Next,*Instruction);
		}
		else Guide = bWork ? TEXT("棚屋已修好") : (bAccepted || bDelivered ? TEXT("小屋收拾好了") : TEXT("小屋收拾好了，去书房看老顾的邮件"));
	}
	if (bAccepted && !bAtShed && Reno->AreShedErrandsDone() && !bNearDesk) Guide += TEXT("\n回书房使用电脑交房");
	Guide += bNearDesk ? TEXT("\n按 F 使用电脑") : TEXT("\n按 M 查看手机");
	ProgressLabel->SetText(FText::FromString(FString::Printf(TEXT("余额 ¥%d\n"), GetWalletBalance()) + Guide));
	ProgressCard->SetVisibility(bDeviceOpen ? EVisibility::Collapsed : EVisibility::HitTestInvisible);
	if (!bDeviceOpen) return;

	FString Mail = TEXT("还记得咱俩钓鱼时躲雨的那间棚屋吗？门口有块板松了，地上全是泥。你有空帮我收拾一下吗？");
	FString MailBody = Mail;
	auto* Commission = BoundCommissionSubsystem.Get();
	if (CommissionState == ELakesideCommissionState::Delivered)
	{
		MailBody = FString::Printf(TEXT("棚屋已经收拾好了，谢谢你。下回我带鱼竿。\n\n基础工钱 ¥%d"), Commission ? Commission->GetLastBasePayout() : 0);
		if (Commission && Commission->GetLastBonusPayout() > 0)
		{
			MailBody += FString::Printf(TEXT("\n讲究奖金 ¥%d"), Commission->GetLastBonusPayout());
		}
	}
	else if (CommissionState == ELakesideCommissionState::Accepted)
	{
		if (Reno->AreShedErrandsDone())
		{
			MailBody = Reno->AreHomeErrandsDone()
				? TEXT("棚屋收拾好了\n小屋也收拾好了\n讲究奖金 ¥300 一起付")
				: FString::Printf(TEXT("棚屋收拾好了\n小屋还剩 %d 件\n现在交房拿 ¥1,200\n收拾完小屋再交房，多拿 ¥300"), Reno->GetHomeRemainingCount());
		}
		else
		{
			MailBody = Mail + TEXT("\n\n你已答应帮老顾修棚屋\n\n基础工钱 ¥1,200\n小屋和棚屋都收拾利索再交房，多付 ¥300");
		}
	}
	else
	{
		MailBody = Mail + TEXT("\n\n基础工钱 ¥1,200\n小屋和棚屋都收拾利索再交房，多付 ¥300");
	}
	const FString BalanceLine = FString::Printf(TEXT("余额 ¥%d\n\n"), GetWalletBalance());
	FString TitleText = TEXT("老顾");
	FString BodyText = BalanceLine + Conversation;
	FString ListText;
	if (bSentPorchNote || bWork)
	{
		ListText = bWork ? TEXT("栈桥棚屋") : TEXT("收拾小屋");
		ListText += Pending;
		if (!Done.IsEmpty()) ListText += TEXT("\n\n已完成") + Done;
	}
	if (bDesktop)
	{
		for (int32 Index = 0; Index < OsPageLabels.Num(); ++Index)
		{
			if (OsPageLabels[Index].IsValid())
			{
				OsPageLabels[Index]->SetColorAndOpacity(FSlateColor(Index == OsPage
					? FLinearColor(.96f, .75f, .46f)
					: FLinearColor(.72f, .78f, .82f)));
			}
		}
		const FString PageNames[4] = { TEXT("邮件"), TEXT("委托"), TEXT("家居商城"), TEXT("财务") };
		TitleText = TEXT("Lakeside OS  ") + PageNames[FMath::Clamp(OsPage, 0, 3)];
		if (OsPage == 1)
		{
			const FString StateLine = CommissionState == ELakesideCommissionState::NotAccepted
				? TEXT("还没接老顾的委托")
				: (CommissionState == ELakesideCommissionState::Accepted
					? TEXT("老顾的棚屋正在修")
					: TEXT("老顾的棚屋已经交房"));
			BodyText = FString::Printf(TEXT("%s\n\n棚屋还剩 %d 件\n小屋家务还剩 %d 件\n\n基础工钱 ¥%d"),
				*StateLine, Reno->GetShedRemainingCount(), Reno->GetHomeRemainingCount(),
				ULakesideCommissionSubsystem::BaseReward);
			if (CommissionState != ELakesideCommissionState::Delivered)
			{
				BodyText += TEXT("\n小屋和棚屋都收拾利索再交房，多付 ¥300");
			}
			else if (Commission)
			{
				BodyText += FString::Printf(TEXT("\n这次拿到基础工钱 ¥%d"), Commission->GetLastBasePayout());
				if (Commission->GetLastBonusPayout() > 0)
				{
					BodyText += FString::Printf(TEXT("\n这次拿到讲究奖金 ¥%d"), Commission->GetLastBonusPayout());
				}
			}
			FString HomeList, ShedList;
			for (const auto& Task : Reno->GetErrands())
			{
				FString& Target = Task.bShed ? ShedList : HomeList;
				Target += TEXT("\n") + FString(Task.bDone ? TEXT("已做完 ") : TEXT("还没做 ")) + Task.Action;
			}
			ListText = TEXT("小屋家务") + HomeList + TEXT("\n\n棚屋") + ShedList;
		}
		else if (OsPage == 2)
		{
			FString ShopBody = BalanceLine;
			const int32 Balance = GetWalletBalance();
			for (const FLakesideFurnitureItem& Item : Reno->GetFurnitureCatalog())
			{
				ShopBody += FString::Printf(TEXT("%s  ¥%d  %s\n"),
					*Item.DisplayName.ToString(), Item.Price,
					Balance >= Item.Price ? TEXT("余额够") : TEXT("余额不够"));
			}
			BodyText = ShopBody;
			ListText = FString::Printf(TEXT("已经买下 %d 件家具\n关掉电脑，按 5 号键拿家具工具，在屋里就能摆放，收起家具会全额退款"), GetOwnedFurnitureCount());
		}
		else if (OsPage == 3)
		{
			const FString CommissionLine = CommissionState == ELakesideCommissionState::NotAccepted
				? TEXT("还没接")
				: (CommissionState == ELakesideCommissionState::Accepted ? TEXT("进行中") : TEXT("已交房"));
			BodyText = FString::Printf(TEXT("余额 ¥%d\n工具等级 %s\n委托状态 %s\n已经买下 %d 件家具"),
				GetWalletBalance(), GetToolLevel() >= 2 ? TEXT("二级") : TEXT("一级"),
				*CommissionLine, GetOwnedFurnitureCount());
			if (CommissionState == ELakesideCommissionState::Delivered && Commission)
			{
				BodyText += FString::Printf(TEXT("\n上次工钱 ¥%d"), Commission->GetLastBasePayout());
				if (Commission->GetLastBonusPayout() > 0)
				{
					BodyText += FString::Printf(TEXT("\n上次讲究奖金 ¥%d"), Commission->GetLastBonusPayout());
				}
			}
			ListText = TEXT("家具在屋里收起会全额退款，买错了不用担心");
		}
		else
		{
			BodyText = BalanceLine + MailBody;
		}
	}
	else if (!ListText.IsEmpty())
	{
		ListText += TEXT("\n\n家具在书房电脑的家居商城里挑");
	}
	DeviceTitle->SetText(FText::FromString(TitleText));
	Messages->SetWrapTextAt(bDesktop ? 640.f : 400.f);
	DeviceTitle->SetColorAndOpacity(FSlateColor(bDesktop ? FLinearColor(.56f,.79f,1.f) : FLinearColor(.64f,.89f,.77f)));
	Messages->SetText(FText::FromString(BodyText));
	Checklist->SetText(FText::FromString(ListText));
	FString Hint;
	if (bDesktop)
	{
		if (OsPage == 0 && CommissionState == ELakesideCommissionState::NotAccepted) Hint = TEXT("按回车答应老顾\n");
		else if (OsPage == 0 && CommissionState == ELakesideCommissionState::Accepted && Reno->AreShedErrandsDone()) Hint = TEXT("按回车交房\n");
		Hint += TEXT("按 Tab 换一页\n按 Esc 或 F 离开电脑");
	}
	else
	{
		if (IsCommissionAcceptedOrDelivered() || bAtShed)
			Hint = bShowShed ? TEXT("按 Tab 查看小屋清单\n") : TEXT("按 Tab 查看棚屋清单\n");
		if (!bReplied && CommissionState == ELakesideCommissionState::NotAccepted) Hint += TEXT("按回车给老顾报个平安\n");
		Hint += TEXT("按 Esc 或 M 收起手机");
	}
	DeviceHint->SetText(FText::FromString(Hint));
}

void ALakesideHUD::HandleRenovationToast(FText Message, float DurationSeconds)
{
	ShowNote(Message, DurationSeconds);
}
