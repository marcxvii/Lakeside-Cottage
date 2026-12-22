#include "Core/LakesideHUD.h"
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
		TimeSub->OnTimePresetChanged.AddDynamic(this, &ALakesideHUD::HandleTimePresetChanged);
	}

	if (ULakesideRenovationSubsystem* RenoSub = World->GetSubsystem<ULakesideRenovationSubsystem>())
	{
		BoundRenovationSubsystem = RenoSub;
		RenoSub->OnStatsChanged.AddDynamic(this, &ALakesideHUD::HandleRenovationStatsChanged);
		RenoSub->OnToast.AddDynamic(this, &ALakesideHUD::HandleRenovationToast);
		HandleRenovationStatsChanged(RenoSub->GetStats());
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

	if (ALakesideCharacter* Char = BoundCharacter.Get())
	{
		Char->OnToolChanged.RemoveDynamic(this, &ALakesideHUD::HandleToolChanged);
	}
	BoundCharacter.Reset();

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
		ShowNote(FText::FromString(TEXT("老顾：飞机停稳了就沿着岸灯往松林里走，我在湖边等你")), 6.0f);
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

	if (!bSentCoastNote && Loc.X < -10000.0f)
	{
		bSentCoastNote = true;
		ShowNote(FText::FromString(TEXT("老顾：飞机停稳了就沿着岸灯往松林里走，我在湖边等你")), 6.0f);
		return;
	}

	if (!bSentRevealNote && Loc.X > -6500.0f && Loc.X < -3200.0f && FMath::Abs(Loc.Y) < 4000.0f)
	{
		bSentRevealNote = true;
		ShowNote(FText::FromString(TEXT("老顾：高处正好能望见内湖和你的小屋，下坡就到")), 5.5f);
		return;
	}

	if (!bSentPorchNote && Loc.Size2D() < 1100.0f)
	{
		bSentPorchNote = true;
		ShowNote(FText::FromString(TEXT("老顾：推门进去看看，收拾完来栈桥棚屋找我")), 5.5f);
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
	InteractComp->OnPromptChanged.AddDynamic(this, &ALakesideHUD::HandlePromptChanged);
	HandlePromptChanged(!InteractComp->GetFocusedPrompt().IsEmpty(), InteractComp->GetFocusedPrompt());

	if (ALakesideCharacter* OldChar = BoundCharacter.Get())
	{
		OldChar->OnToolChanged.RemoveDynamic(this, &ALakesideHUD::HandleToolChanged);
	}
	BoundCharacter = Char;
	Char->OnToolChanged.AddDynamic(this, &ALakesideHUD::HandleToolChanged);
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
					.Text(FText::FromString(TEXT("在城市连轴转了几年，是时候停下来喘口气")))
				]
				+ SVerticalBox::Slot().AutoHeight().Padding(FMargin(0.0f, 0.0f, 0.0f, 12.0f)).HAlign(HAlign_Center)
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 20))
					.ColorAndOpacity(FSlateColor(FLinearColor(0.92f, 0.91f, 0.87f, 1.0f)))
					.Text(FText::FromString(TEXT("老顾在海边的这座小岛上留了一栋木屋给你")))
				]
				+ SVerticalBox::Slot().AutoHeight().Padding(FMargin(0.0f, 0.0f, 0.0f, 28.0f)).HAlign(HAlign_Center)
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 20))
					.ColorAndOpacity(FSlateColor(FLinearColor(0.92f, 0.91f, 0.87f, 1.0f)))
					.Text(FText::FromString(TEXT("顺着碎石小路往高处走，到了就给我发消息")))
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
	const FString Summary = FString::Printf(
		TEXT("翻新进度 已完成 %d 共 %d 项"),
		Stats.GetCompletedTasks(),
		Stats.GetTotalTasks());
	ProgressLabel->SetText(FText::FromString(Summary));
	ProgressCard->SetVisibility(EVisibility::HitTestInvisible);
}

void ALakesideHUD::HandleRenovationToast(FText Message, float DurationSeconds)
{
	ShowNote(Message, DurationSeconds);
}
