#include "Core/LakesideHUD.h"
#include "Components/AudioComponent.h"
#include "Sound/SoundWaveProcedural.h"
#include "LakesideCottageUE.h"
#include "Brushes/SlateRoundedBoxBrush.h"
#include "Core/LakesideAudioSubsystem.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "Economy/LakesideCommissionSubsystem.h"
#include "Economy/LakesideWalletSubsystem.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "Framework/Application/SlateApplication.h"
#include "GameFramework/PlayerController.h"
#include "Player/LakesideCharacter.h"
#include "Player/LakesideInteractComponent.h"
#include "Renovation/LakesideRenovationSubsystem.h"
#include "Styling/CoreStyle.h"
#include "TimerManager.h"
#include "Widgets/Input/SButton.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/Layout/SScaleBox.h"
#include "Widgets/Layout/SScrollBox.h"
#include "Widgets/Layout/SSpacer.h"
#include "Widgets/Layout/SUniformGridPanel.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"
#include "Widgets/SViewport.h"
#include "Widgets/Text/STextBlock.h"

namespace LakesideUI
{
	const FLinearColor TextPrimary(0.95f, 0.94f, 0.90f, 1.0f);
	const FLinearColor TextSecondary(0.70f, 0.75f, 0.79f, 1.0f);
	const FLinearColor TextMuted(0.50f, 0.56f, 0.60f, 1.0f);
	const FLinearColor TextDone(0.50f, 0.68f, 0.58f, 0.85f);

	const FLinearColor AccentAmber(0.95f, 0.72f, 0.34f, 1.0f);
	const FLinearColor AccentMint(0.38f, 0.80f, 0.58f, 1.0f);
	const FLinearColor AccentSky(0.42f, 0.72f, 0.96f, 1.0f);
	const FLinearColor AccentRed(0.88f, 0.42f, 0.38f, 1.0f);

	const FLinearColor BgCard(0.024f, 0.033f, 0.042f, 0.96f);
	const FLinearColor BgCardAlt(0.036f, 0.048f, 0.060f, 0.98f);
	const FLinearColor BgSidebar(0.014f, 0.020f, 0.026f, 0.98f);
	const FLinearColor BgTitleBar(0.010f, 0.015f, 0.020f, 1.0f);
}

void ALakesideHUD::InitBrushes()
{
	if (BrushGlassDark.IsValid())
	{
		return;
	}
	const FLinearColor BorderSoft(0.14f, 0.19f, 0.23f, 0.65f);
	const FLinearColor BorderStrong(0.20f, 0.26f, 0.31f, 0.85f);

	BrushGlassDark = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.014f, 0.020f, 0.026f, 0.84f), 10.0f, BorderSoft, 1.0f);
	BrushGlassCard = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.022f, 0.031f, 0.039f, 0.92f), 8.0f, FLinearColor(0.12f, 0.16f, 0.20f, 0.55f), 1.0f);

	BrushPhoneFrame = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.045f, 0.056f, 0.068f, 0.99f), 28.0f, BorderStrong, 2.0f);
	BrushPhoneScreen = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.016f, 0.023f, 0.030f, 0.99f), 20.0f);

	BrushDesktopFrame = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.018f, 0.025f, 0.032f, 0.98f), 14.0f, BorderStrong, 1.5f);
	BrushDesktopSidebar = MakeShared<FSlateRoundedBoxBrush>(LakesideUI::BgSidebar, 10.0f, FLinearColor(0.10f, 0.14f, 0.17f, 0.55f), 1.0f);
	BrushDesktopCard = MakeShared<FSlateRoundedBoxBrush>(LakesideUI::BgCard, 10.0f, FLinearColor(0.13f, 0.18f, 0.22f, 0.55f), 1.0f);

	BrushPillAmber = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.45f, 0.30f, 0.10f, 0.35f), 6.0f, FLinearColor(0.95f, 0.72f, 0.34f, 0.60f), 1.0f);
	BrushPillMint = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.08f, 0.32f, 0.20f, 0.40f), 6.0f, FLinearColor(0.38f, 0.80f, 0.58f, 0.60f), 1.0f);
	BrushPillSky = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.08f, 0.22f, 0.38f, 0.40f), 6.0f, FLinearColor(0.42f, 0.72f, 0.96f, 0.60f), 1.0f);
	BrushPillNeutral = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.09f, 0.12f, 0.15f, 0.55f), 6.0f, FLinearColor(0.18f, 0.23f, 0.27f, 0.55f), 1.0f);

	BrushButtonPrimary = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.055f, 0.25f, 0.17f, 1.0f), 8.0f, FLinearColor(0.26f, 0.68f, 0.48f, 0.85f), 1.2f);
	BrushButtonSubtle = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.042f, 0.056f, 0.070f, 0.95f), 8.0f, FLinearColor(0.15f, 0.20f, 0.24f, 0.70f), 1.0f);

	BrushCheckPending = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.03f, 0.04f, 0.05f, 0.90f), 4.0f, FLinearColor(0.95f, 0.72f, 0.34f, 0.85f), 1.5f);
	BrushCheckDone = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.08f, 0.34f, 0.22f, 0.95f), 4.0f, FLinearColor(0.38f, 0.80f, 0.58f, 0.95f), 1.0f);

	BrushProgressTrack = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.06f, 0.08f, 0.10f, 0.95f), 3.0f);
	BrushProgressFill = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(1.0f, 1.0f, 1.0f, 1.0f), 3.0f);

	BrushChatLaoGu = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.035f, 0.052f, 0.062f, 0.98f), 12.0f, FLinearColor(0.14f, 0.20f, 0.22f, 0.65f), 1.0f);
	BrushChatPlayer = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.05f, 0.18f, 0.14f, 0.98f), 12.0f, FLinearColor(0.18f, 0.44f, 0.36f, 0.65f), 1.0f);
	BrushAvatarCircle = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(0.08f, 0.26f, 0.19f, 1.0f), 16.0f);
	BrushDotSolid = MakeShared<FSlateRoundedBoxBrush>(FLinearColor(1.0f, 1.0f, 1.0f, 1.0f), 6.0f);
}

void ALakesideHUD::BeginPlay()
{
	Super::BeginPlay();
	InitBrushes();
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
		TimeSub->OnDisplaySettingsChanged.AddUniqueDynamic(this, &ALakesideHUD::HandleDisplaySettingsChanged);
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
		CommissionSub->OnCommissionByIdChanged.AddUniqueDynamic(this, &ALakesideHUD::HandleCommissionByIdChanged);
		SeedConversationFromCommission();
	}

	if (ULakesideSaveGameSubsystem* SaveSub = World->GetSubsystem<ULakesideSaveGameSubsystem>())
	{
		BoundSaveSubsystem = SaveSub;
	}

	RefreshGuide();
	World->GetTimerManager().SetTimer(
		LandmarkTimer, this, &ALakesideHUD::CheckArrivalLandmarks, 0.75f, true);
}

void ALakesideHUD::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	if (UWorld* World = GetWorld())
	{
		World->GetTimerManager().ClearTimer(BindRetryTimer);
		World->GetTimerManager().ClearTimer(CallTimer);
		World->GetTimerManager().ClearTimer(RingtoneTimer);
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
		TimeSub->OnDisplaySettingsChanged.RemoveDynamic(this, &ALakesideHUD::HandleDisplaySettingsChanged);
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
		CommissionSub->OnCommissionByIdChanged.RemoveDynamic(this, &ALakesideHUD::HandleCommissionByIdChanged);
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
			PC->bShowMouseCursor = false;
			PC->SetInputMode(FInputModeGameOnly());
			PC->SetIgnoreMoveInput(false);
			PC->SetIgnoreLookInput(false);
		}
	}
	bDeviceOpen = false;
	SetActorTickEnabled(false);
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

	StopRingtone();
	RemoveSlateHUD();
	Super::EndPlay(EndPlayReason);
}

void ALakesideHUD::AppendChat(bool bFromPlayer, const FString& Line)
{
	ChatLines.Add(FChatLine{ bFromPlayer, Line });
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
		World->GetTimerManager().ClearTimer(CallTimer);
		World->GetTimerManager().ClearTimer(RingtoneTimer);
	}
	WalkStartedAt = GetWorld() ? GetWorld()->GetTimeSeconds() : 0;
	RefreshGuide();
	UE_LOG(LogLakeside, Display, TEXT("Arrival intro finished; quiet walk begins"));
}

FText ALakesideHUD::GetOpeningPageText() const
{
	static const TCHAR* Pages[] = {
		TEXT("不知不觉，我已经工作十年了。\n每天醒来，上班，回家，日子就这样一天天过去。\n我渐渐变得麻木，也早已厌倦了这样的生活。"),
		TEXT("直到某天早上醒来，我不想再这么过下去了。\n我告诉自己，该换一种生活了。"),
		TEXT("我拜托一个住在无名小岛上的朋友，\n帮我买下了一间湖边木屋。"),
		TEXT("我没有告诉任何人。\n在一个寻常的清晨，我坐上飞机，来到了那座岛。\n飞机在岸边落地。")
	};
	return FText::FromString(FString(Pages[FMath::Clamp(OpeningPage, 0, 3)]) + TEXT("\n\n") + (OpeningPage < 3 ? TEXT("点击鼠标左键继续") : TEXT("点击鼠标左键出发")));
}

void ALakesideHUD::AdvanceOpeningIntro()
{
	if (!bOpeningIntroActive) return;
	if (++OpeningPage >= 4)
	{
		DismissOpeningIntro();
		return;
	}
	if (IntroBody.IsValid()) IntroBody->SetText(GetOpeningPageText());
}

void ALakesideHUD::PlayRingtone()
{
	if (bArrivalCallRinging && RingtoneAudio)
	{
		// Original two-note phone chime, generated locally. No borrowed audio.
		TArray<int16> Samples;
		constexpr int32 Rate = 24000;
		Samples.SetNumZeroed(Rate);
		for (int32 i = 0; i < Samples.Num(); ++i)
		{
			const float T = float(i) / Rate;
			const float Local = FMath::Fmod(T, 0.5f);
			const float Env = FMath::Clamp(Local / 0.015f, 0.f, 1.f) * FMath::Clamp((0.32f - Local) / 0.12f, 0.f, 1.f);
			const float Hz = T < 0.5f ? 660.f : 880.f;
			Samples[i] = int16(6000.f * Env * FMath::Sin(2.f * PI * Hz * T));
		}
		RingtoneWave->ResetAudio();
		RingtoneWave->QueueAudio(reinterpret_cast<const uint8*>(Samples.GetData()), Samples.Num() * sizeof(int16));
		RingtoneAudio->Play();
		UE_LOG(LogLakeside, Display, TEXT("Arrival ringtone component playing=%d queuedBytes=%d"), RingtoneAudio->IsPlaying(), RingtoneWave->GetAvailableAudioByteCount());
	}
}

void ALakesideHUD::StopRingtone()
{
	if (GetWorld()) GetWorld()->GetTimerManager().ClearTimer(RingtoneTimer);
	if (RingtoneAudio)
	{
		RingtoneAudio->Stop();
		UE_LOG(LogLakeside, Display, TEXT("Arrival ringtone stopped playing=%d"), RingtoneAudio->IsPlaying());
	}
}

void ALakesideHUD::StartArrivalCall()
{
	bSentCoastNote = true;
	bArrivalCallRinging = true;
	RingtoneWave = NewObject<USoundWaveProcedural>(this);
	RingtoneWave->SetSampleRate(24000);
	RingtoneWave->NumChannels = 1;
	RingtoneWave->Duration = INDEFINITELY_LOOPING_DURATION;
	RingtoneAudio = NewObject<UAudioComponent>(this);
	RingtoneAudio->bAutoDestroy = false;
	RingtoneAudio->bIsUISound = true;
	RingtoneAudio->SetSound(RingtoneWave);
	RingtoneAudio->RegisterComponentWithWorld(GetWorld());
	PlayRingtone();
	GetWorld()->GetTimerManager().SetTimer(RingtoneTimer, this, &ALakesideHUD::PlayRingtone, 3.f, true);
	GetWorld()->GetTimerManager().SetTimer(CallTimer, this, &ALakesideHUD::FinishMissedCall, 15.f, false);
	CallLabel->SetText(FText::FromString(TEXT("老顾来电\n按 M 接听")));
	CallCard->SetVisibility(EVisibility::HitTestInvisible);
	UE_LOG(LogLakeside, Display, TEXT("Arrival ringing started at %.2f"), GetWorld()->GetTimeSeconds());
	RefreshGuide();
}

bool ALakesideHUD::AnswerArrivalCall()
{
	if (!bArrivalCallRinging) return false;
	bArrivalCallRinging = false;
	bArrivalCallActive = true;
	StopRingtone();
	GetWorld()->GetTimerManager().ClearTimer(CallTimer);
	if (bDeviceOpen) CloseDevice();
	CallLine = 0;
	AdvanceCallDialogue();
	UE_LOG(LogLakeside, Display, TEXT("Arrival answered; ringtone stopped"));
	return true;
}

void ALakesideHUD::AdvanceCallDialogue()
{
	static const TCHAR* Lines[] = {
		TEXT("到岛上了吧？刚才听见飞机声了，路上还顺利？"),
		TEXT("顺着碎石路走，过了木桥就能看见湖。你买的木屋就在湖边。"),
		TEXT("屋子有阵子没人住了。我给你留了些工具，先安顿下来，缺什么再找我。")
	};
	if (CallLine >= UE_ARRAY_COUNT(Lines))
	{
		bArrivalCallActive = false;
		CallCard->SetVisibility(EVisibility::Collapsed);
		RefreshGuide();
		return;
	}
	const FString Line = Lines[CallLine++];
	AppendChat(false, Line);
	CallLabel->SetText(FText::FromString(TEXT("老顾\n") + Line));
	CallCard->SetVisibility(EVisibility::HitTestInvisible);
	GetWorld()->GetTimerManager().SetTimer(CallTimer, this, &ALakesideHUD::AdvanceCallDialogue, 7.f, false);
	if (bDeviceOpen) RebuildDeviceView();
}

void ALakesideHUD::FinishMissedCall()
{
	bArrivalCallRinging = false;
	StopRingtone();
	CallCard->SetVisibility(EVisibility::Collapsed);
	AppendChat(false, TEXT("刚听见飞机声，给你打电话没接，估计在路上。顺着碎石路过木桥就能看见湖，你买的木屋就在湖边。屋里留了些工具，先安顿，缺什么再找我。"));
	ShowNote(FText::FromString(TEXT("未接来电已转为短信，按 M 查看")), 6.f);
	RefreshGuide();
	UE_LOG(LogLakeside, Display, TEXT("Arrival missed call converted to SMS at %.2f; ringtone stopped"), GetWorld()->GetTimeSeconds());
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
	const bool bShed = FVector::Dist2D(Loc, FVector(-2600, 6200, 0)) < 650;
	if (bNearDesk != bDesk || bAtShed != bShed)
	{
		bNearDesk = bDesk;
		bAtShed = bShed;
		RefreshGuide();
	}

	if (!bSentCoastNote && bOpeningIntroFinished && Loc.X > -12500.f &&
		GetWorld()->GetTimeSeconds() - WalkStartedAt >= 25.f && !bDeviceOpen)
	{
		StartArrivalCall();
		return;
	}
	if (!bSentCoastNote || bArrivalCallRinging || bArrivalCallActive) return;

	if (!bSentPorchNote && !bSentRevealNote && Loc.X > -6500.0f && Loc.X < -3200.0f && FMath::Abs(Loc.Y) < 5500.0f)
	{
		bSentRevealNote = true;
		AppendChat(false, TEXT("过了木桥就往坡下走，湖边那栋就是。"));
		RefreshGuide();
		ShowNote(FText::FromString(TEXT("老顾发来了去小屋的路线")), 5.5f);
		return;
	}

	if (!bSentPorchNote && Loc.Size2D() < 1100.0f)
	{
		bSentPorchNote = true;
		AppendChat(false, TEXT("屋里有几个旧箱子，扔进餐桌旁的筐里就行。拖把和锤子都给你留了。"));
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
		if (const auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>(); Save && Save->HasLoadedSave())
		{
			// A restored journey has already arrived. Do not replay the flight or arrival call.
			bOpeningIntroFinished = true;
			bSentCoastNote = true;
			bSentRevealNote = true;
			bSentPorchNote = true;
			RefreshGuide();
		}

		if (!bOpeningIntroFinished && !bOpeningIntroActive && Char->GetActorLocation().X < -10000.0f)
		{
			bOpeningIntroActive = true;
			Char->SetOpeningIntroLocked(true);
			if (IntroCurtain.IsValid())
			{
				IntroCurtain->SetVisibility(EVisibility::Visible);
			}
			RefreshGuide();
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
	InitBrushes();

	RootOverlay = SNew(SOverlay)
		// Subtle center reticle dot
		+ SOverlay::Slot()
		.HAlign(HAlign_Center)
		.VAlign(VAlign_Center)
		[
			SAssignNew(ReticleWidget, SBox)
			.WidthOverride(4.0f)
			.HeightOverride(4.0f)
			[
				SNew(SBorder)
				.BorderImage(BrushDotSolid.Get())
				.BorderBackgroundColor(FLinearColor(1.0f, 1.0f, 1.0f, 0.78f))
			]
		]
		// Context interaction prompt pill below reticle
		+ SOverlay::Slot()
		.HAlign(HAlign_Center)
		.VAlign(VAlign_Center)
		.Padding(FMargin(0.0f, 64.0f, 0.0f, 0.0f))
		[
			SAssignNew(PromptPill, SBorder)
			.Visibility(EVisibility::Collapsed)
			.Padding(FMargin(16.0f, 8.0f))
			.BorderImage(BrushGlassDark.Get())
			[
				SAssignNew(PromptLabel, STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 15))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
				.Text(FText::GetEmpty())
			]
		]
		// Active tool readout pill
		+ SOverlay::Slot()
		.HAlign(HAlign_Center)
		.VAlign(VAlign_Bottom)
		.Padding(FMargin(0.0f, 0.0f, 0.0f, 30.0f))
		[
			SAssignNew(ToolPill, SBorder)
			.Visibility(EVisibility::Collapsed)
			.Padding(FMargin(18.0f, 8.0f))
			.BorderImage(BrushGlassDark.Get())
			[
				SAssignNew(ToolLabel, STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 14))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
				.Text(FText::GetEmpty())
			]
		]
		// WoW-style collapsible quest tracker (top-right, toggle with L)
		+ SOverlay::Slot()
		.HAlign(HAlign_Right)
		.VAlign(VAlign_Top)
		.Padding(FMargin(0.0f, 22.0f, 24.0f, 0.0f))
		[
			SAssignNew(QuestTrackerContainer, SBox)
			.WidthOverride(300.0f)
		]
		// Transient toast notification card
		+ SOverlay::Slot()
		.HAlign(HAlign_Left)
		.VAlign(VAlign_Bottom)
		.Padding(FMargin(28.0f, 0.0f, 0.0f, 28.0f))
		[
			SAssignNew(NoteCard, SBorder)
			.Visibility(EVisibility::Collapsed)
			.Padding(FMargin(16.0f, 10.0f))
			.BorderImage(BrushGlassDark.Get())
			[
				SAssignNew(NoteLabel, STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 14))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
				.Text(FText::GetEmpty())
			]
		]
		// Time-of-day badge
		+ SOverlay::Slot()
		.HAlign(HAlign_Right)
		.VAlign(VAlign_Bottom)
		.Padding(FMargin(0.0f, 0.0f, 28.0f, 28.0f))
		[
			SAssignNew(TimeBadge, SBorder)
			.Visibility(EVisibility::Collapsed)
			.Padding(FMargin(14.0f, 7.0f))
			.BorderImage(BrushGlassDark.Get())
			[
				SAssignNew(TimeBadgeLabel, STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
				.Text(FText::GetEmpty())
			]
		]
		// Interactive device overlay (Phone / Lakeside OS)
		+ SOverlay::Slot()
		.HAlign(HAlign_Fill)
		.VAlign(VAlign_Fill)
		[
			SAssignNew(DeviceOverlay, SBorder)
			.Visibility(EVisibility::Collapsed)
			.HAlign(HAlign_Center)
			.VAlign(VAlign_Center)
			.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
			.BorderBackgroundColor(FLinearColor(0.006f, 0.014f, 0.020f, 0.62f))
			.OnMouseButtonDown_Lambda([](const FGeometry&, const FPointerEvent&) -> FReply
			{
				// Swallow backdrop clicks so they never fall through to tools or world interaction.
				return FReply::Handled();
			})
			[
				SNew(SScaleBox)
				.Stretch(EStretch::ScaleToFit)
				.StretchDirection(EStretchDirection::DownOnly)
				[
					SAssignNew(DeviceContentSlot, SBox)
				]
			]
		]
		+ SOverlay::Slot().HAlign(HAlign_Center).VAlign(VAlign_Bottom).Padding(24.f, 0.f, 24.f, 100.f)
		[
			SAssignNew(CallCard, SBorder)
			.Visibility(EVisibility::Collapsed)
			.BorderImage(BrushGlassDark.Get()).Padding(20.f)
			[
				SAssignNew(CallLabel, STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 17))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
				.WrapTextAt(760.f)
			]
		]
		// Opening black card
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
				+ SVerticalBox::Slot().AutoHeight().Padding(24.f, 0.f, 24.f, 32.f)
				[
					SAssignNew(IntroBody, STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 20))
					.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
					.WrapTextAt(900.f)
					.Text(GetOpeningPageText())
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
	ReticleWidget.Reset();
	PromptPill.Reset();
	PromptLabel.Reset();
	ToolPill.Reset();
	ToolLabel.Reset();
	QuestTrackerContainer.Reset();
	DeviceOverlay.Reset();
	DeviceContentSlot.Reset();
	IntroCurtain.Reset();
	NoteCard.Reset();
	NoteLabel.Reset();
	TimeBadge.Reset();
	TimeBadgeLabel.Reset();
}

bool ALakesideHUD::IsContextPromptVisible() const
{
	return PromptPill.IsValid() && PromptPill->GetVisibility().IsVisible();
}

bool ALakesideHUD::IsToolPromptVisible() const
{
	return ToolPill.IsValid() && ToolPill->GetVisibility().IsVisible();
}

FText ALakesideHUD::GetToolPromptText() const
{
	return ToolLabel.IsValid() ? ToolLabel->GetText() : FText::GetEmpty();
}

bool ALakesideHUD::IsReticleVisible() const
{
	return ReticleWidget.IsValid() && ReticleWidget->GetVisibility().IsVisible();
}

bool ALakesideHUD::IsQuestTrackerVisible() const
{
	return QuestTrackerContainer.IsValid() && QuestTrackerContainer->GetVisibility().IsVisible();
}

void ALakesideHUD::FocusGameViewport()
{
	if (IsActorBeingDestroyed()) return;
	UWorld* World = GetWorld();
	UGameViewportClient* Viewport = World ? World->GetGameViewport() : nullptr;
	if (!Viewport || !FSlateApplication::IsInitialized())
	{
		return;
	}
	TSharedPtr<SViewport> ViewportWidget = Viewport->GetGameViewportWidget();
	if (!ViewportWidget.IsValid())
	{
		return;
	}
	FSlateApplication& SlateApp = FSlateApplication::Get();
	if (SlateApp.GetKeyboardFocusedWidget() != ViewportWidget)
	{
		SlateApp.SetKeyboardFocus(ViewportWidget, EFocusCause::SetDirectly);
	}
}

void ALakesideHUD::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	// Buttons, scrollbars and non-focusable panels must never leave keyboard focus
	// off the game viewport while a device is open, otherwise Esc/M/F/Tab/Enter
	// stop reaching the character input bindings.
	if (bDeviceOpen)
	{
		FocusGameViewport();
	}
}

void ALakesideHUD::RefreshHudChromeVisibility()
{
	if (ReticleWidget.IsValid())
	{
		ReticleWidget->SetVisibility(bDeviceOpen ? EVisibility::Collapsed : EVisibility::HitTestInvisible);
	}
	if (PromptPill.IsValid())
	{
		PromptPill->SetVisibility(!bDeviceOpen && bHasContextPrompt ? EVisibility::HitTestInvisible : EVisibility::Collapsed);
	}
	if (ToolPill.IsValid())
	{
		ToolPill->SetVisibility(!bDeviceOpen && bShowToolPrompt ? EVisibility::HitTestInvisible : EVisibility::Collapsed);
	}
}

void ALakesideHUD::HandlePromptChanged(bool bHasPrompt, FText PromptText)
{
	bHasContextPrompt = bHasPrompt;
	RefreshToolPrompt();
	if (!PromptPill.IsValid() || !PromptLabel.IsValid())
	{
		return;
	}

	PromptLabel->SetText(PromptText);
	PromptPill->SetVisibility(!bDeviceOpen && bHasPrompt ? EVisibility::HitTestInvisible : EVisibility::Collapsed);
}

void ALakesideHUD::HandleTimePresetChanged(ELakesideTimePreset NewPreset, FText DisplayName)
{
	if (TimeBadge.IsValid() && TimeBadgeLabel.IsValid())
	{
		TimeBadgeLabel->SetText(DisplayName);
		TimeBadge->SetVisibility(EVisibility::HitTestInvisible);
		if (UWorld* World = GetWorld())
		{
			World->GetTimerManager().ClearTimer(TimeBadgeTimer);
			World->GetTimerManager().SetTimer(
				TimeBadgeTimer, this, &ALakesideHUD::HideTimeBadge, 2.2f, false);
		}
	}
	if (bDeviceOpen)
	{
		RebuildDeviceView();
	}
}

void ALakesideHUD::HandleDisplaySettingsChanged(float BrightnessOffsetEV, float ContrastScale)
{
	if (bDeviceOpen)
	{
		RebuildDeviceView();
	}
}

void ALakesideHUD::HandleToolChanged(ELakesideTool NewTool, FText DetailText)
{
	LastToolPromptTool = NewTool;
	if (!ToolPill.IsValid() || !ToolLabel.IsValid())
	{
		return;
	}
	const bool bShow = (NewTool != ELakesideTool::Hand) && !DetailText.IsEmpty();
	bShowToolPrompt = bShow;
	RefreshGuide();
	ToolLabel->SetText(DetailText);
	ToolPill->SetVisibility(!bDeviceOpen && bShow ? EVisibility::HitTestInvisible : EVisibility::Collapsed);
}

void ALakesideHUD::HandleRenovationStatsChanged(const FLakesideRenovationStats& Stats)
{
	RefreshToolPrompt();
	RefreshGuide();
}

void ALakesideHUD::RefreshToolPrompt()
{
	if (ALakesideCharacter* Char = BoundCharacter.Get())
	{
		const ELakesideTool Tool = Char->GetCurrentTool();
		const FText DetailText = Char->GetToolDetailText();
		const bool bShow = (Tool != ELakesideTool::Hand) && !DetailText.IsEmpty();
		if (Tool == LastToolPromptTool && bShow == bShowToolPrompt &&
			(!bShow || GetToolPromptText().ToString() == DetailText.ToString()))
		{
			return;
		}
		HandleToolChanged(Tool, DetailText);
	}
}

ELakesideCommissionState ALakesideHUD::GetCommissionState() const
{
	return BoundCommissionSubsystem.IsValid()
		? BoundCommissionSubsystem.Get()->GetState()
		: ELakesideCommissionState::NotAccepted;
}

ELakesideCommissionState ALakesideHUD::GetPierCommissionState() const
{
	return BoundCommissionSubsystem.IsValid()
		? BoundCommissionSubsystem.Get()->GetCommissionStateById(TEXT("pier_lighting"))
		: ELakesideCommissionState::NotAccepted;
}

ELakesideCommissionState ALakesideHUD::GetLakeHouse2CommissionState() const
{
	return BoundCommissionSubsystem.IsValid()
		? BoundCommissionSubsystem.Get()->GetCommissionStateById(TEXT("lakehouse2_warm_lights"))
		: ELakesideCommissionState::NotAccepted;
}

ELakesideCommissionState ALakesideHUD::GetWestStudioCommissionState() const
{
	return BoundCommissionSubsystem.IsValid()
		? BoundCommissionSubsystem.Get()->GetCommissionStateById(TEXT("west_studio_warm_lights"))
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

FText ALakesideHUD::GetCurrentTimePresetName() const
{
	const ELakesideTimePreset Preset = BoundTimeSubsystem.IsValid()
		? BoundTimeSubsystem.Get()->GetCurrentPreset()
		: ELakesideTimePreset::Day;
	return ULakesideTimeOfDaySubsystem::GetPresetDisplayName(Preset);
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
	AppendChat(true, TEXT("棚子的事交给我。"));
	AppendChat(false, TEXT("谢了！从小屋往湖边的栈桥走，棚子就在岸边。"));
	if (State == ELakesideCommissionState::Delivered)
	{
		AppendChat(true, TEXT("棚屋收拾好了，你过去看看。"));
		AppendChat(false, TEXT("工钱给你转过去了。湖对面的灯我给你留着。"));
	}
	const ELakesideCommissionState PierState = GetPierCommissionState();
	if (PierState == ELakesideCommissionState::Accepted)
	{
		AppendChat(true, TEXT("栈桥照明的事我来看看。"));
		AppendChat(false, TEXT("行，桥窄你小心点。灯座都在栈桥边上，修好三处就能亮了。"));
	}
	else if (PierState == ELakesideCommissionState::Delivered)
	{
		AppendChat(true, TEXT("栈桥灯修好了，你看看亮不亮。"));
		AppendChat(false, TEXT("亮堂多了。工钱给你转过去了，晚上钓鱼也方便。"));
	}
	const ELakesideCommissionState LakeState = GetLakeHouse2CommissionState();
	if (LakeState == ELakesideCommissionState::Accepted)
	{
		AppendChat(true, TEXT("东北湖屋那盏灯的事我来看看。"));
		AppendChat(false, TEXT("行，屋里壁炉旁有处木板松了，地面也留着污渍。都收拾好，屋里的灯就能全亮起来。"));
	}
	else if (LakeState == ELakesideCommissionState::Delivered)
	{
		AppendChat(true, TEXT("湖屋收拾好了，你看看亮不亮。"));
		AppendChat(false, TEXT("亮堂多了。工钱给你转过去了，晚上在湖边也能看见暖光。"));
	}
	const ELakesideCommissionState WestState = GetWestStudioCommissionState();
	if (WestState == ELakesideCommissionState::Accepted)
	{
		AppendChat(true, TEXT("西岸画室那盏灯的事我来看看。"));
		AppendChat(false, TEXT("行，屋里茶炉旁有处栏杆坏了，地面也留着污渍。都收拾好，屋里的灯就能全亮起来。"));
	}
	else if (WestState == ELakesideCommissionState::Delivered)
	{
		AppendChat(true, TEXT("画室收拾好了，你看看亮不亮。"));
		AppendChat(false, TEXT("亮堂多了。工钱给你转过去了，晚上在湖边也能看见暖光。"));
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

void ALakesideHUD::HandleCommissionByIdChanged(FName CommissionId, ELakesideCommissionState NewState)
{
	if ((CommissionId == TEXT("pier_lighting") || CommissionId == TEXT("lakehouse2_warm_lights") || CommissionId == TEXT("west_studio_warm_lights")) && NewState == ELakesideCommissionState::Accepted)
	{
		bReplied = true;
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

void ALakesideHUD::ToggleQuestTracker()
{
	if (bOpeningIntroActive || bDeviceOpen)
	{
		return;
	}
	bQuestTrackerExpanded = !bQuestTrackerExpanded;
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayDeviceToggle(bQuestTrackerExpanded);
		}
	}
	RebuildQuestTracker();
}

void ALakesideHUD::SetQuestTrackerExpanded(bool bExpanded)
{
	bQuestTrackerExpanded = bExpanded;
	RebuildQuestTracker();
}

void ALakesideHUD::SetOsPage(int32 PageIndex)
{
	// Leaving the saves page cancels any half-finished confirmation there.
	bPendingNewSaveSlot = false;
	PendingDeleteSaveSlot.Empty();
	OsPage = FMath::Clamp(PageIndex, 0, 5);
	if (bDeviceOpen && bDesktop)
	{
		RebuildDeviceView();
	}
}

void ALakesideHUD::SetPhoneTab(int32 TabIndex)
{
	PhoneTab = FMath::Clamp(TabIndex, 0, 2);
	if (bDeviceOpen && !bDesktop)
	{
		RebuildDeviceView();
	}
}

void ALakesideHUD::RequestNewSaveSlot()
{
	bPendingNewSaveSlot = true;
	PendingDeleteSaveSlot.Empty();
	if (bDeviceOpen && bDesktop)
	{
		RebuildDeviceView();
	}
}

void ALakesideHUD::ConfirmNewSaveSlot()
{
	bPendingNewSaveSlot = false;
	PendingDeleteSaveSlot.Empty();
	if (ULakesideSaveGameSubsystem* SaveSub = BoundSaveSubsystem.Get())
	{
		// On success the level reloads into the fresh slot; on failure the
		// save page simply rebuilds so the player can try again.
		if (!SaveSub->CreateNewSaveSlot(TEXT("")))
		{
			ShowNote(FText::FromString(TEXT("新存档没建好，旧进度已保留")), 4.5f);
			RebuildDeviceView();
		}
	}
	else
	{
		RebuildDeviceView();
	}
}

void ALakesideHUD::SwitchSaveSlot(const FString& SlotName)
{
	bPendingNewSaveSlot = false;
	PendingDeleteSaveSlot.Empty();
	if (ULakesideSaveGameSubsystem* SaveSub = BoundSaveSubsystem.Get())
	{
		if (!SaveSub->SwitchToSaveSlot(SlotName))
		{
			ShowNote(FText::FromString(TEXT("这个存档没读出来，旧进度已保留")), 4.5f);
			RebuildDeviceView();
		}
	}
	else
	{
		RebuildDeviceView();
	}
}

void ALakesideHUD::RequestDeleteSaveSlot(const FString& SlotName)
{
	bPendingNewSaveSlot = false;
	PendingDeleteSaveSlot = SlotName;
	if (bDeviceOpen && bDesktop)
	{
		RebuildDeviceView();
	}
}

void ALakesideHUD::ConfirmDeleteSaveSlot(const FString& SlotName)
{
	if (PendingDeleteSaveSlot != SlotName)
	{
		return;
	}
	PendingDeleteSaveSlot.Empty();
	if (ULakesideSaveGameSubsystem* SaveSub = BoundSaveSubsystem.Get())
	{
		if (!SaveSub->DeleteSaveSlot(SlotName))
		{
			ShowNote(FText::FromString(TEXT("这个存档没删掉，请再试一次")), 4.5f);
		}
	}
	RebuildDeviceView();
}

void ALakesideHUD::CancelSaveSlotAction()
{
	bPendingNewSaveSlot = false;
	PendingDeleteSaveSlot.Empty();
	if (bDeviceOpen && bDesktop)
	{
		RebuildDeviceView();
	}
}

void ALakesideHUD::SetShowShed(bool bShed)
{
	bShowShed = bShed;
	if (bDeviceOpen)
	{
		RebuildDeviceView();
	}
}

void ALakesideHUD::ToggleDevice(bool bComputer)
{
	if (bOpeningIntroActive || !DeviceOverlay.IsValid() || (!bDeviceOpen && bComputer && !NearComputer()))
	{
		return;
	}
	APlayerController* PC = GetOwningPlayerController();
	ALakesideCharacter* Player = PC ? Cast<ALakesideCharacter>(PC->GetPawn()) : nullptr;
	if (!Player)
	{
		return;
	}
	if (bDeviceOpen && bComputer != bDesktop)
	{
		return;
	}
	if (bDeviceOpen)
	{
		CloseDevice();
		return;
	}
	bDeviceOpen = true;
	bDesktop = bComputer;
	if (bDesktop)
	{
		OsPage = 0;
	}
	else
	{
		PhoneTab = 0;
		// While the shed job is active, open the phone on the job the player just took.
		bShowShed = bAtShed || (GetCommissionState() == ELakesideCommissionState::Accepted &&
			BoundRenovationSubsystem.IsValid() && !BoundRenovationSubsystem->AreShedErrandsDone());
	}
	HideNote();

	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayDeviceToggle(true);
		}
	}

	PC->bShowMouseCursor = true;
	PC->SetInputMode(FInputModeGameAndUI()
		.SetLockMouseToViewportBehavior(EMouseLockMode::DoNotLock)
		.SetHideCursorDuringCapture(false));
	PC->SetIgnoreMoveInput(true);
	PC->SetIgnoreLookInput(true);
	DeviceOverlay->SetVisibility(EVisibility::Visible);
	RefreshHudChromeVisibility();
	FocusGameViewport();
	RefreshGuide();
}

void ALakesideHUD::CloseDevice()
{
	if (!bDeviceOpen)
	{
		return;
	}
	// Closing the computer cancels any half-finished save confirmation.
	bPendingNewSaveSlot = false;
	PendingDeleteSaveSlot.Empty();
	bDeviceOpen = false;
	bDesktop = false;
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayDeviceToggle(false);
		}
	}
	if (APlayerController* PC = GetOwningPlayerController())
	{
		if (ALakesideCharacter* Player = Cast<ALakesideCharacter>(PC->GetPawn()))
		{
			Player->SetMouseCaptured(true);
		}
		else
		{
			PC->bShowMouseCursor = false;
			PC->SetInputMode(FInputModeGameOnly());
		}
		PC->SetIgnoreMoveInput(false);
		PC->SetIgnoreLookInput(false);
	}
	if (DeviceOverlay.IsValid())
	{
		DeviceOverlay->SetVisibility(EVisibility::Collapsed);
	}
	RefreshHudChromeVisibility();
	RefreshGuide();
}

void ALakesideHUD::SwitchList()
{
	if (!bDeviceOpen)
	{
		return;
	}
	if (bDesktop)
	{
		OsPage = (OsPage + 1) % 6;
		RebuildDeviceView();
		return;
	}
	PhoneTab = (PhoneTab + 1) % 3;
	RebuildDeviceView();
}

void ALakesideHUD::Respond()
{
	if (!bDeviceOpen)
	{
		return;
	}
	ULakesideCommissionSubsystem* Commission = BoundCommissionSubsystem.Get();
	if (bDesktop)
	{
		if (OsPage != 0 || !Commission)
		{
			return;
		}
		const ELakesideCommissionState State = Commission->GetState();
		const ELakesideCommissionState PierState = GetPierCommissionState();
		const ELakesideCommissionState LakeState = GetLakeHouse2CommissionState();
		const ELakesideCommissionState WestState = GetWestStudioCommissionState();
		if (WestState == ELakesideCommissionState::Accepted)
		{
			if (Commission->DeliverCommissionById(TEXT("west_studio_warm_lights")))
			{
				AppendChat(true, TEXT("画室收拾好了，你看看亮不亮。"));
				AppendChat(false, TEXT("亮堂多了。工钱给你转过去了，晚上在湖边也能看见暖光。"));
			}
		}
		else if (WestState == ELakesideCommissionState::NotAccepted && LakeState == ELakesideCommissionState::Delivered)
		{
			if (Commission->AcceptCommissionById(TEXT("west_studio_warm_lights")))
			{
				bReplied = true;
				AppendChat(true, TEXT("西岸画室那盏灯的事我来看看。"));
				AppendChat(false, TEXT("行，屋里茶炉旁有处栏杆坏了，地面也留着污渍。都收拾好，屋里的灯就能全亮起来。"));
			}
		}
		else if (LakeState == ELakesideCommissionState::Accepted)
		{
			if (Commission->DeliverCommissionById(TEXT("lakehouse2_warm_lights")))
			{
				AppendChat(true, TEXT("湖屋收拾好了，你看看亮不亮。"));
				AppendChat(false, TEXT("亮堂多了。工钱给你转过去了，晚上在湖边也能看见暖光。"));
			}
		}
		else if (LakeState == ELakesideCommissionState::NotAccepted && PierState == ELakesideCommissionState::Delivered)
		{
			if (Commission->AcceptCommissionById(TEXT("lakehouse2_warm_lights")))
			{
				bReplied = true;
				AppendChat(true, TEXT("东北湖屋那盏灯的事我来看看。"));
				AppendChat(false, TEXT("行，屋里壁炉旁有处木板松了，地面也留着污渍。都收拾好，屋里的灯就能全亮起来。"));
			}
		}
		else if (PierState == ELakesideCommissionState::Accepted)
		{
			if (Commission->DeliverCommissionById(TEXT("pier_lighting")))
			{
				AppendChat(true, TEXT("栈桥灯修好了，你看看亮不亮。"));
				AppendChat(false, TEXT("亮堂多了。工钱给你转过去了，晚上钓鱼也方便。"));
			}
		}
		else if (PierState == ELakesideCommissionState::NotAccepted && State == ELakesideCommissionState::Delivered)
		{
			if (Commission->AcceptCommissionById(TEXT("pier_lighting")))
			{
				bReplied = true;
				AppendChat(true, TEXT("栈桥照明的事我来看看。"));
				AppendChat(false, TEXT("行，桥窄你小心点。灯座都在栈桥边上，修好三处就能亮了。"));
			}
		}
		else if (State == ELakesideCommissionState::NotAccepted)
		{
			if (Commission->AcceptCommission())
			{
				bSeededCommissionConversation = true;
				bReplied = true;
				AppendChat(true, TEXT("棚子的事交给我。"));
				AppendChat(false, TEXT("谢了！从小屋往湖边的栈桥走，棚子就在岸边。"));
			}
		}
		else if (State == ELakesideCommissionState::Accepted)
		{
			const bool bWasSeeded = bSeededCommissionConversation;
			if (Commission->DeliverCommission())
			{
				if (bWasSeeded)
				{
					AppendChat(true, TEXT("棚屋收拾好了，你过去看看。"));
					AppendChat(false, TEXT("工钱给你转过去了。湖对面的灯我给你留着。"));
				}
				bSeededCommissionConversation = true;
			}
		}
	}
	else if (ChatLines.Num() > 0 && !IsCommissionAcceptedOrDelivered() && !bReplied)
	{
		bReplied = true;
		AppendChat(true, TEXT("落地了，别惦记。"));
		AppendChat(false, TEXT("还有件事想请你帮忙，邮件发你了。书房在卧室隔壁。"));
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
	RebuildQuestTracker();
	if (bDeviceOpen)
	{
		RebuildDeviceView();
	}
}

TSharedRef<SWidget> ALakesideHUD::BuildPillBadge(const FString& Text, const FLinearColor& BgColor, const FLinearColor& TextColor, int32 FontSize)
{
	const FSlateBrush* Brush = BrushPillNeutral.Get();
	if (BgColor.R > 0.7f && BgColor.G > 0.5f && BgColor.B < 0.5f)
	{
		Brush = BrushPillAmber.Get();
	}
	else if (BgColor.G > 0.6f && BgColor.R < 0.5f && BgColor.B < 0.7f)
	{
		Brush = BrushPillMint.Get();
	}
	else if (BgColor.B > 0.7f && BgColor.R < 0.6f)
	{
		Brush = BrushPillSky.Get();
	}

	return SNew(SBorder)
		.BorderImage(Brush)
		.Padding(FMargin(8.0f, 3.0f))
		[
			SNew(STextBlock)
			.Font(FCoreStyle::GetDefaultFontStyle("Bold", FontSize))
			.ColorAndOpacity(FSlateColor(TextColor))
			.Text(FText::FromString(Text))
		];
}

TSharedRef<SWidget> ALakesideHUD::BuildProgressBar(float Fraction, const FLinearColor& FillColor, float Height)
{
	const float Clamped = FMath::Clamp(Fraction, 0.0f, 1.0f);
	return SNew(SBox)
		.HeightOverride(Height)
		[
			SNew(SBorder)
			.BorderImage(BrushProgressTrack.Get())
			.Padding(0.0f)
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot()
				.FillWidth(FMath::Max(0.001f, Clamped))
				[
					SNew(SBorder)
					.Visibility(Clamped > 0.005f ? EVisibility::HitTestInvisible : EVisibility::Collapsed)
					.BorderImage(BrushProgressFill.Get())
					.BorderBackgroundColor(FillColor)
				]
				+ SHorizontalBox::Slot()
				.FillWidth(FMath::Max(0.001f, 1.0f - Clamped))
				[
					SNew(SSpacer)
				]
			]
		];
}

TSharedRef<SWidget> ALakesideHUD::BuildActionButton(const FString& Text, const FLinearColor& BgColor, const FLinearColor& TextColor, TFunction<void()> OnClick, int32 FontSize, FMargin Padding)
{
	const bool bPrimary = (BgColor.G > 0.45f && BgColor.R < 0.40f);
	TWeakObjectPtr<ALakesideHUD> WeakHud(this);
	return SNew(SButton)
		.ButtonStyle(FCoreStyle::Get(), "NoBorder")
		.IsFocusable(false)
		.OnClicked_Lambda([Fn = MoveTemp(OnClick), WeakHud]()
		{
			if (Fn)
			{
				Fn();
			}
			if (WeakHud.IsValid() && WeakHud->bDeviceOpen)
			{
				WeakHud->FocusGameViewport();
			}
			return FReply::Handled();
		})
		[
			SNew(SBorder)
			.BorderImage(bPrimary ? BrushButtonPrimary.Get() : BrushButtonSubtle.Get())
			.Padding(Padding)
			.HAlign(HAlign_Center)
			.VAlign(VAlign_Center)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Bold", FontSize))
				.ColorAndOpacity(FSlateColor(TextColor))
				.Text(FText::FromString(Text))
			]
		];
}

TSharedRef<SWidget> ALakesideHUD::BuildObjectiveRow(const FString& Text, const FString& Hint, bool bDone, bool bShowHint, float WrapWidth)
{
	TSharedRef<SWidget> CheckBox = SNew(SBox)
		.WidthOverride(14.0f)
		.HeightOverride(14.0f)
		[
			SNew(SBorder)
			.BorderImage(bDone ? BrushCheckDone.Get() : BrushCheckPending.Get())
			.HAlign(HAlign_Center)
			.VAlign(VAlign_Center)
			[
				SNew(SBox)
				.WidthOverride(6.0f)
				.HeightOverride(6.0f)
				.Visibility(bDone ? EVisibility::HitTestInvisible : EVisibility::Collapsed)
				[
					SNew(SBorder)
					.BorderImage(BrushDotSolid.Get())
					.BorderBackgroundColor(FLinearColor(0.95f, 1.0f, 0.96f, 0.95f))
				]
			]
		];

	TSharedRef<SVerticalBox> TextCol = SNew(SVerticalBox)
		+ SVerticalBox::Slot().AutoHeight()
		[
			SNew(STextBlock)
			.Font(FCoreStyle::GetDefaultFontStyle(bDone ? "Regular" : "Regular", 12))
			.ColorAndOpacity(FSlateColor(bDone ? LakesideUI::TextDone : LakesideUI::TextPrimary))
			.WrapTextAt(WrapWidth)
			.Text(FText::FromString(Text))
		];

	if (!bDone && bShowHint && !Hint.IsEmpty())
	{
		TextCol->AddSlot()
			.AutoHeight()
			.Padding(FMargin(0.0f, 2.0f, 0.0f, 0.0f))
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
				.ColorAndOpacity(FSlateColor(LakesideUI::AccentAmber))
				.WrapTextAt(WrapWidth)
				.Text(FText::FromString(Hint))
			];
	}

	return SNew(SHorizontalBox)
		+ SHorizontalBox::Slot()
		.AutoWidth()
		.VAlign(VAlign_Top)
		.Padding(FMargin(0.0f, 2.0f, 8.0f, 0.0f))
		[
			CheckBox
		]
		+ SHorizontalBox::Slot()
		.FillWidth(1.0f)
		.VAlign(VAlign_Top)
		[
			TextCol
		];
}

FString ALakesideHUD::GetCommissionNextAction(bool bComputer) const
{
	const auto* Reno = BoundRenovationSubsystem.Get();
	if (!Reno) return FString();
	const auto State = GetCommissionState();
	const auto PierState = GetPierCommissionState();
	const auto LakeState = GetLakeHouse2CommissionState();
	const auto WestState = GetWestStudioCommissionState();
	if (WestState == ELakesideCommissionState::Accepted)
	{
		if (Reno->AreWestStudioTargetsDone())
			return bComputer ? TEXT("画室已收拾好，去邮件页交房领工钱") : TEXT("画室已收拾好，回书房电脑交房领工钱");
		return FString::Printf(TEXT("去西岸画室收拾暖灯，还剩 %d 处"), Reno->GetWestStudioRemainingCount());
	}
	if (WestState == ELakesideCommissionState::NotAccepted && LakeState == ELakesideCommissionState::Delivered)
		return bComputer ? TEXT("去邮件页接老顾的西岸画室委托") : TEXT("去书房电脑接老顾的新委托");
	if (LakeState == ELakesideCommissionState::Accepted)
	{
		if (Reno->AreLakeHouse2TargetsDone())
			return bComputer ? TEXT("湖屋已收拾好，去邮件页交房领工钱") : TEXT("湖屋已收拾好，回书房电脑交房领工钱");
		return FString::Printf(TEXT("去东北湖屋收拾暖灯，还剩 %d 处"), Reno->GetLakeHouse2RemainingCount());
	}
	if (LakeState == ELakesideCommissionState::NotAccepted && PierState == ELakesideCommissionState::Delivered)
		return bComputer ? TEXT("去邮件页接老顾的东北湖屋委托") : TEXT("去书房电脑接老顾的新委托");
	if (PierState == ELakesideCommissionState::Accepted)
	{
		if (Reno->ArePierLampsRepaired())
			return bComputer ? TEXT("栈桥灯已修好，去邮件页交房领工钱") : TEXT("栈桥灯已修好，回书房电脑交房领工钱");
		return FString::Printf(TEXT("去对岸栈桥修好三处灯座，还剩 %d 处"), Reno->GetPierLampRemainingCount());
	}
	if (PierState == ELakesideCommissionState::NotAccepted && State == ELakesideCommissionState::Delivered)
		return bComputer ? TEXT("去邮件页接老顾的栈桥照明委托") : TEXT("去书房电脑接老顾的新委托");
	if (State == ELakesideCommissionState::NotAccepted)
		return bComputer ? TEXT("去邮件页接老顾的棚屋委托") : TEXT("去书房电脑看老顾的委托邮件");
	if (State == ELakesideCommissionState::Accepted)
	{
		if (Reno->AreShedErrandsDone())
			return bComputer ? TEXT("棚屋已修好，去邮件页交房领工钱") : TEXT("棚屋已修好，回书房电脑交房领工钱");
		return FString::Printf(TEXT("去湖边栈桥收拾棚屋，还剩 %d 件"), Reno->GetShedRemainingCount());
	}
	return Reno->AreHomeErrandsDone()
		? (bComputer ? TEXT("工钱已到账，去家居商城挑选家具") : TEXT("工钱已到账，去书房电脑挑选家具"))
		: FString::Printf(TEXT("工钱已到账，小屋还有 %d 件家务可做"), Reno->GetHomeRemainingCount());
}

void ALakesideHUD::RebuildQuestTracker()
{
	if (!QuestTrackerContainer.IsValid())
	{
		return;
	}
	if (bDeviceOpen || bOpeningIntroActive ||
		(bOpeningIntroFinished && (!bSentCoastNote || bArrivalCallRinging || bArrivalCallActive)))
	{
		QuestTrackerContainer->SetVisibility(EVisibility::Collapsed);
		return;
	}
	ULakesideRenovationSubsystem* Reno = BoundRenovationSubsystem.Get();
	if (!Reno)
	{
		QuestTrackerContainer->SetVisibility(EVisibility::Collapsed);
		return;
	}

	QuestTrackerContainer->SetVisibility(EVisibility::HitTestInvisible);

	const ELakesideCommissionState CommissionState = GetCommissionState();
	const bool bAccepted = CommissionState == ELakesideCommissionState::Accepted;
	const bool bDelivered = CommissionState == ELakesideCommissionState::Delivered;
	const ALakesideCharacter* PlayerForCarry = BoundCharacter.Get();
	const bool bHoldingCottageItem = PlayerForCarry && (PlayerForCarry->GetHeldTrash() || PlayerForCarry->GetCarriedItem());
	const bool bShedFocus = bAtShed || (bAccepted && !bHoldingCottageItem);
	const bool bPierFocus = GetPierCommissionState() == ELakesideCommissionState::Accepted;
	const bool bLakeFocus = GetLakeHouse2CommissionState() == ELakesideCommissionState::Accepted;
	const bool bWestFocus = GetWestStudioCommissionState() == ELakesideCommissionState::Accepted;

	TArray<ULakesideRenovationSubsystem::FErrand> Pending;
	TArray<ULakesideRenovationSubsystem::FErrand> Done;
	for (const auto& Task : Reno->GetErrands())
	{
		// The fourth job errands only show while that job is active, the
		// third job errands only show for the third job, and the pier lamps
		// only show for the second job, so earlier lists stay clean.
		const bool bShown = bWestFocus ? Task.bWestStudio : bLakeFocus ? Task.bLakeHouse2 : bPierFocus ? Task.bPierLamp : (!Task.bPierLamp && !Task.bLakeHouse2 && !Task.bWestStudio && Task.bShed == bShedFocus);
		if (!bShown)
		{
			continue;
		}
		if (Task.bDone)
		{
			Done.Add(Task);
		}
		else
		{
			Pending.Add(Task);
		}
	}

	// Keep the held-item action separate from unrelated pending errands.
	FString ActiveHintOverride;
	if (!bShedFocus)
	{
		if (const ALakesideCharacter* Player = BoundCharacter.Get())
		{
			if (Player->GetHeldTrash())
			{
				ActiveHintOverride = TEXT("对准餐桌旁的废料筐按 E 放入");
			}
			else if (Player->GetCarriedItem())
			{
				ActiveHintOverride = TEXT("对准壁炉右侧标记按 E 安放");
			}
		}
	}

	const int32 Total = Pending.Num() + Done.Num();
	const float Progress = Total > 0 ? static_cast<float>(Done.Num()) / static_cast<float>(Total) : 1.0f;

	FString QuestTitle = TEXT("前往湖边小屋");
	FString StatusSummary;
	if (bWestFocus)
	{
		QuestTitle = TEXT("收拾西岸画室暖灯");
		StatusSummary = Pending.Num() > 0
			? FString::Printf(TEXT("已完成 %d 处，还剩 %d 处"), Done.Num(), Pending.Num())
			: TEXT("回书房电脑交房");
	}
	else if (bLakeFocus)
	{
		QuestTitle = TEXT("收拾东北湖屋暖灯");
		StatusSummary = Pending.Num() > 0
			? FString::Printf(TEXT("已完成 %d 处，还剩 %d 处"), Done.Num(), Pending.Num())
			: TEXT("回书房电脑交房");
	}
	else if (bPierFocus)
	{
		QuestTitle = TEXT("修好栈桥三处灯座");
		StatusSummary = Pending.Num() > 0
			? FString::Printf(TEXT("已修好 %d 处，还剩 %d 处"), Done.Num(), Pending.Num())
			: TEXT("回书房电脑交房");
	}
	else if (bDelivered && !bShedFocus && Reno->AreHomeErrandsDone())
	{
		QuestTitle = TEXT("老顾的棚屋已交房");
		StatusSummary = TEXT("去书房电脑挑选家具");
	}
	else if (bShedFocus || bSentPorchNote)
	{
		QuestTitle = bShedFocus ? TEXT("修整栈桥棚屋") : TEXT("收拾湖畔小屋");
		if (Pending.Num() > 0)
		{
			StatusSummary = FString::Printf(TEXT("已完成 %d 件，还剩 %d 件"), Done.Num(), Pending.Num());
		}
		else
		{
			StatusSummary = bShedFocus
				? (bAccepted ? TEXT("回书房电脑交房") : TEXT("棚屋已经修好"))
				: GetCommissionNextAction();
		}
	}
	else
	{
		StatusSummary = TEXT("沿碎石路穿过松林");
	}

	TSharedRef<SVerticalBox> CardBody = SNew(SVerticalBox)
		// Header row: title + balance pill + collapse hint
		+ SVerticalBox::Slot().AutoHeight()
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Bold", 14))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
				.Text(FText::FromString(QuestTitle))
			]
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(6.0f, 0.0f, 0.0f, 0.0f)
			[
				BuildPillBadge(FString::Printf(TEXT("¥%d"), GetWalletBalance()), LakesideUI::AccentMint, LakesideUI::AccentMint, 11)
			]
		]
		// Summary + L toggle badge
		+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 6.0f, 0.0f, 5.0f)
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
				.Text(FText::FromString(StatusSummary))
			]
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextMuted))
				.Text(FText::FromString(bQuestTrackerExpanded ? TEXT("L 收起") : TEXT("L 展开")))
			]
		];

	// Progress bar when inside home/shed errands
	if (Total > 0 && (bSentPorchNote || bShedFocus || bPierFocus || bLakeFocus || bWestFocus))
	{
		CardBody->AddSlot()
			.AutoHeight()
			.Padding(0.0f, 0.0f, 0.0f, bQuestTrackerExpanded ? 8.0f : 0.0f)
			[
				BuildProgressBar(Progress, Pending.Num() == 0 ? LakesideUI::AccentMint : LakesideUI::AccentAmber, 5.0f)
			];
	}

	if (bQuestTrackerExpanded && (bSentPorchNote || bShedFocus || bPierFocus || bLakeFocus || bWestFocus))
	{
		TSharedRef<SVerticalBox> ObjBox = SNew(SVerticalBox);

		if (!ActiveHintOverride.IsEmpty())
		{
			ObjBox->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 7.0f)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
				.ColorAndOpacity(FSlateColor(LakesideUI::AccentAmber))
				.WrapTextAt(270.0f)
				.Text(FText::FromString(ActiveHintOverride))
			];
		}
		for (int32 i = 0; i < Pending.Num(); ++i)
		{
			const bool bShowHint = (i == 0) && ActiveHintOverride.IsEmpty();
			ObjBox->AddSlot()
				.AutoHeight()
				.Padding(0.0f, 0.0f, 0.0f, 5.0f)
				[
					BuildObjectiveRow(Pending[i].Action, Pending[i].Hint, false, bShowHint, 232.0f)
				];
		}

		if (Done.Num() > 0)
		{
			ObjBox->AddSlot()
				.AutoHeight()
				.Padding(0.0f, Pending.Num() > 0 ? 6.0f : 0.0f, 0.0f, 4.0f)
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Bold", 11))
					.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
					.Text(FText::FromString(FString::Printf(TEXT("已完成 %d 件"), Done.Num())))
				];

			for (const auto& Task : Done)
			{
				ObjBox->AddSlot()
					.AutoHeight()
					.Padding(0.0f, 0.0f, 0.0f, 3.0f)
					[
						BuildObjectiveRow(Task.Action, FString(), true, false, 232.0f)
					];
			}
		}

		// Secondary shortcut line for commission delivery or devices
		const FString FooterLine = GetCommissionNextAction();

		ObjBox->AddSlot()
			.AutoHeight()
			.Padding(0.0f, 6.0f, 0.0f, 0.0f)
			[
				SNew(SBorder)
				.BorderImage(BrushGlassCard.Get())
				.Padding(FMargin(8.0f, 5.0f))
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
					.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
					.WrapTextAt(290.0f)
					.Text(FText::FromString(FooterLine))
				]
			];

		CardBody->AddSlot()
			.AutoHeight()
			[
				ObjBox
			];
	}
	else if (bQuestTrackerExpanded)
	{
		CardBody->AddSlot()
			.AutoHeight()
			.Padding(0.0f, 4.0f, 0.0f, 0.0f)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextMuted))
				.Text(FText::FromString(bSentCoastNote ? TEXT("按 M 查看手机") : TEXT("W A S D 走动，鼠标转动视角")))
			];
	}

	QuestTrackerContainer->SetContent(
		SNew(SBorder)
		.BorderImage(BrushGlassDark.Get())
		.Padding(FMargin(14.0f, 11.0f))
		[
			CardBody
		]);
}

void ALakesideHUD::RebuildDeviceView()
{
	if (!DeviceContentSlot.IsValid())
	{
		return;
	}
	DeviceContentSlot->SetContent(bDesktop ? BuildDesktopView() : BuildPhoneView());
}

TSharedRef<SWidget> ALakesideHUD::BuildPhoneView()
{
	ULakesideRenovationSubsystem* Reno = BoundRenovationSubsystem.Get();
	const ELakesideCommissionState CommissionState = GetCommissionState();
	const int32 Balance = GetWalletBalance();

	// Screen content by active phone tab (0 chat, 1 tasks, 2 furniture preview)
	TSharedRef<SVerticalBox> Body = SNew(SVerticalBox);

	if (PhoneTab == 0)
	{
		// Header contact bar
		Body->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 10.0f)
		[
			SNew(SBorder)
			.BorderImage(BrushGlassCard.Get())
			.Padding(FMargin(10.0f, 8.0f))
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 10.0f, 0.0f)
				[
					SNew(SBox).WidthOverride(34.0f).HeightOverride(34.0f)
					[
						SNew(SBorder)
						.BorderImage(BrushAvatarCircle.Get())
						.HAlign(HAlign_Center)
						.VAlign(VAlign_Center)
						[
							SNew(STextBlock)
							.Font(FCoreStyle::GetDefaultFontStyle("Bold", 14))
							.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
							.Text(FText::FromString(TEXT("顾")))
						]
					]
				]
				+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
				[
					SNew(SVerticalBox)
					+ SVerticalBox::Slot().AutoHeight()
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Bold", 14))
						.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
						.Text(FText::FromString(TEXT("老顾")))
					]
					+ SVerticalBox::Slot().AutoHeight()
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
						.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
						.Text(FText::FromString(TEXT("在线")))
					]
				]
			]
		];

		// Chat bubbles list
		TSharedRef<SVerticalBox> MsgList = SNew(SVerticalBox);
		if (ChatLines.IsEmpty())
		{
			MsgList->AddSlot().AutoHeight()[SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
				.Text(FText::FromString(TEXT("还没有新消息")))];
		}
		for (const FChatLine& Line : ChatLines)
		{
			TSharedRef<SBorder> Bubble = SNew(SBorder)
				.BorderImage(Line.bFromPlayer ? BrushChatPlayer.Get() : BrushChatLaoGu.Get())
				.Padding(FMargin(12.0f, 9.0f))
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
					.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
					.WrapTextAt(248.0f)
					.LineHeightPercentage(1.22f)
					.Text(FText::FromString(Line.Text))
				];

			MsgList->AddSlot()
				.AutoHeight()
				.Padding(0.0f, 0.0f, 0.0f, 8.0f)
				.HAlign(Line.bFromPlayer ? HAlign_Right : HAlign_Left)
				[
					Bubble
				];
		}

		Body->AddSlot().FillHeight(1.0f)
		[
			SNew(SScrollBox)
			+ SScrollBox::Slot()
			[
				MsgList
			]
		];

		if (ChatLines.Num() > 0 && !bReplied && CommissionState == ELakesideCommissionState::NotAccepted)
		{
			TWeakObjectPtr<ALakesideHUD> WeakThis(this);
			Body->AddSlot().AutoHeight().Padding(0.0f, 10.0f, 0.0f, 0.0f)
			[
				BuildActionButton(TEXT("回复老顾，回车也可"), LakesideUI::AccentMint, LakesideUI::TextPrimary, [WeakThis]() { if (WeakThis.IsValid()) WeakThis->Respond(); }, 13, FMargin(12.0f, 9.0f))
			];
		}
	}
	else if (PhoneTab == 1)
	{
		TWeakObjectPtr<ALakesideHUD> WeakThis(this);
		// Toggle pills for home vs shed
		Body->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 10.0f)
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(0.0f, 0.0f, 6.0f, 0.0f)
			[
				BuildActionButton(TEXT("小屋清单"), !bShowShed ? LakesideUI::AccentMint : LakesideUI::BgCard, !bShowShed ? LakesideUI::TextPrimary : LakesideUI::TextSecondary, [WeakThis]() { if (WeakThis.IsValid()) WeakThis->SetShowShed(false); }, 12, FMargin(8.0f, 7.0f))
			]
			+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(6.0f, 0.0f, 0.0f, 0.0f)
			[
				BuildActionButton(TEXT("棚屋清单"), bShowShed ? LakesideUI::AccentMint : LakesideUI::BgCard, bShowShed ? LakesideUI::TextPrimary : LakesideUI::TextSecondary, [WeakThis]() { if (WeakThis.IsValid()) WeakThis->SetShowShed(true); }, 12, FMargin(8.0f, 7.0f))
			]
		];

		Body->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 10.0f)
		[
			SNew(STextBlock)
			.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
			.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
			.WrapTextAt(280.0f)
			.Text(FText::FromString(GetCommissionNextAction()))
		];

		int32 PendingCount = 0;
		int32 DoneCount = 0;
		TSharedRef<SVerticalBox> ListBox = SNew(SVerticalBox);
		if (Reno)
		{
			bool bFirstPending = true;
			for (const auto& Task : Reno->GetErrands())
			{
				if (Task.bPierLamp || Task.bLakeHouse2 || Task.bWestStudio || Task.bShed != bShowShed || Task.bDone)
				{
					continue;
				}
				PendingCount++;
				ListBox->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 6.0f)
				[
					SNew(SBorder)
					.BorderImage(BrushGlassCard.Get())
					.Padding(FMargin(10.0f, 8.0f))
					[
						BuildObjectiveRow(Task.Action, Task.Hint, false, bFirstPending, 240.0f)
					]
				];
				bFirstPending = false;
			}
			for (const auto& Task : Reno->GetErrands())
			{
				if (Task.bPierLamp || Task.bLakeHouse2 || Task.bWestStudio || Task.bShed != bShowShed || !Task.bDone)
				{
					continue;
				}
				DoneCount++;
				ListBox->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 5.0f)
				[
					SNew(SBorder)
					.BorderImage(BrushGlassCard.Get())
					.Padding(FMargin(10.0f, 7.0f))
					[
						BuildObjectiveRow(Task.Action, FString(), true, false, 240.0f)
					]
				];
			}
		}
		const int32 Total = PendingCount + DoneCount;
		const float Ratio = Total > 0 ? static_cast<float>(DoneCount) / static_cast<float>(Total) : 1.0f;

		Body->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 8.0f)
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 5.0f)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
				.Text(FText::FromString(FString::Printf(TEXT("已完成 %d 件，还剩 %d 件"), DoneCount, PendingCount)))
			]
			+ SVerticalBox::Slot().AutoHeight()
			[
				BuildProgressBar(Ratio, PendingCount == 0 ? LakesideUI::AccentMint : LakesideUI::AccentAmber, 6.0f)
			]
		];

		Body->AddSlot().FillHeight(1.0f)
		[
			SNew(SScrollBox)
			+ SScrollBox::Slot()
			[
				ListBox
			]
		];
	}
	else
	{
		Body->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 8.0f)
		[
			SNew(STextBlock)
			.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
			.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
			.Text(FText::FromString(TEXT("家具在书房电脑里看全貌，屋里按 5 摆放")))
		];

		TSharedRef<SVerticalBox> ShopList = SNew(SVerticalBox);
		if (Reno)
		{
			for (const FLakesideFurnitureItem& Item : Reno->GetFurnitureCatalog())
			{
				const bool bCanBuy = Balance >= Item.Price;
				ShopList->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 7.0f)
				[
					SNew(SBorder)
					.BorderImage(BrushGlassCard.Get())
					.Padding(FMargin(10.0f, 9.0f))
					[
						SNew(SHorizontalBox)
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 10.0f, 0.0f)
						[
							SNew(SBox).WidthOverride(28.0f).HeightOverride(28.0f)
							[
								SNew(SBorder)
								.BorderImage(BrushProgressFill.Get())
								.BorderBackgroundColor(Item.Tint)
							]
						]
						+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
						[
							SNew(SVerticalBox)
							+ SVerticalBox::Slot().AutoHeight()
							[
								SNew(STextBlock)
								.Font(FCoreStyle::GetDefaultFontStyle("Bold", 13))
								.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
								.Text(Item.DisplayName)
							]
							+ SVerticalBox::Slot().AutoHeight()
							[
								SNew(STextBlock)
								.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
								.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
								.Text(FText::FromString(FString::Printf(TEXT("¥%d"), Item.Price)))
							]
						]
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
						[
							BuildPillBadge(bCanBuy ? TEXT("买得起") : FString::Printf(TEXT("差 ¥%d"), Item.Price - Balance),
								bCanBuy ? LakesideUI::AccentMint : LakesideUI::AccentAmber,
								bCanBuy ? LakesideUI::AccentMint : LakesideUI::AccentAmber, 10)
						]
					]
				];
			}
		}

		Body->AddSlot().FillHeight(1.0f)
		[
			SNew(SScrollBox)
			+ SScrollBox::Slot()
			[
				ShopList
			]
		];
	}

	// Bottom 3-tab nav bar
	TWeakObjectPtr<ALakesideHUD> WeakHud(this);
	const FString TabNames[3] = { TEXT("短信"), TEXT("任务"), TEXT("家具") };
	TSharedRef<SHorizontalBox> NavBar = SNew(SHorizontalBox);
	for (int32 i = 0; i < 3; ++i)
	{
		const bool bActive = (PhoneTab == i);
		NavBar->AddSlot()
			.FillWidth(1.0f)
			.Padding(i == 0 ? 0.0f : 3.0f, 0.0f, i == 2 ? 0.0f : 3.0f, 0.0f)
			[
				BuildActionButton(TabNames[i],
					bActive ? LakesideUI::AccentMint : LakesideUI::BgCard,
					bActive ? LakesideUI::TextPrimary : LakesideUI::TextSecondary,
					[WeakHud, i]() { if (WeakHud.IsValid()) WeakHud->SetPhoneTab(i); }, 12, FMargin(8.0f, 8.0f))
			];
	}

	return SNew(SBox)
		.WidthOverride(372.0f)
		.HeightOverride(640.0f)
		[
			SNew(SBorder)
			.BorderImage(BrushPhoneFrame.Get())
			.Padding(12.0f)
			[
				SNew(SBorder)
				.BorderImage(BrushPhoneScreen.Get())
				.Padding(FMargin(16.0f, 12.0f))
				[
					SNew(SVerticalBox)
					// Notch & status bar
					+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center).Padding(0.0f, 0.0f, 0.0f, 10.0f)
					[
						SNew(SBox).WidthOverride(84.0f).HeightOverride(6.0f)
						[
							SNew(SBorder)
							.BorderImage(BrushProgressTrack.Get())
						]
					]
					+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
					[
						SNew(SHorizontalBox)
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
						[
							SNew(STextBlock)
							.Font(FCoreStyle::GetDefaultFontStyle("Bold", 11))
							.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
							.Text(GetCurrentTimePresetName())
						]
						+ SHorizontalBox::Slot().FillWidth(1.0f)
						[
							SNew(SSpacer)
						]
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 8.0f, 0.0f)
						[
							BuildPillBadge(FString::Printf(TEXT("¥%d"), Balance), LakesideUI::AccentMint, LakesideUI::AccentMint, 11)
						]
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
						[
							BuildActionButton(TEXT("收起"), LakesideUI::BgCard, LakesideUI::TextMuted, [WeakHud]() { if (WeakHud.IsValid()) WeakHud->CloseDevice(); }, 10, FMargin(8.0f, 3.0f))
						]
					]
					// Active screen content
					+ SVerticalBox::Slot().FillHeight(1.0f)
					[
						Body
					]
					// Navigation bar
					+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 10.0f, 0.0f, 6.0f)
					[
						NavBar
					]
					// Subtle shortcut footer
					+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center)
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Regular", 10))
						.ColorAndOpacity(FSlateColor(LakesideUI::TextMuted))
						.Text(FText::FromString(TEXT("Tab 换页   Esc 或 M 收起")))
					]
				]
			]
		];
}

TSharedRef<SWidget> ALakesideHUD::BuildDesktopView()
{
	ULakesideRenovationSubsystem* Reno = BoundRenovationSubsystem.Get();
	ULakesideCommissionSubsystem* Commission = BoundCommissionSubsystem.Get();
	ULakesideTimeOfDaySubsystem* TimeSub = BoundTimeSubsystem.Get();
	const ELakesideCommissionState CommissionState = GetCommissionState();
	const int32 Balance = GetWalletBalance();
	const FString PageNames[6] = { TEXT("邮件"), TEXT("委托"), TEXT("家居商城"), TEXT("财务"), TEXT("显示"), TEXT("存档") };

	// Left sidebar navigation
	TWeakObjectPtr<ALakesideHUD> WeakHud(this);
	TWeakObjectPtr<ULakesideTimeOfDaySubsystem> WeakTime(TimeSub);
	TSharedRef<SVerticalBox> SideNav = SNew(SVerticalBox);
	for (int32 i = 0; i < 6; ++i)
	{
		const bool bActive = (OsPage == i);
		SideNav->AddSlot()
			.AutoHeight()
			.Padding(0.0f, 0.0f, 0.0f, 8.0f)
			[
				BuildActionButton(PageNames[i],
					bActive ? LakesideUI::AccentMint : LakesideUI::BgCard,
					bActive ? LakesideUI::TextPrimary : LakesideUI::TextSecondary,
					[WeakHud, i]() { if (WeakHud.IsValid()) WeakHud->SetOsPage(i); }, 13, FMargin(14.0f, 10.0f))
			];
	}
	SideNav->AddSlot().FillHeight(1.0f)[ SNew(SSpacer) ];
	SideNav->AddSlot().AutoHeight()
	[
		SNew(SBorder)
		.BorderImage(BrushDesktopCard.Get())
		.Padding(FMargin(12.0f, 10.0f))
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight()
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextMuted))
				.Text(FText::FromString(TEXT("当前余额")))
			]
			+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 2.0f, 0.0f, 0.0f)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Bold", 18))
				.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
				.Text(FText::FromString(FString::Printf(TEXT("¥%d"), Balance)))
			]
		]
	];

	// Main page content
	TSharedRef<SVerticalBox> Main = SNew(SVerticalBox);

	if (OsPage == 0)
	{
		// Mail page
		const bool bSettled = CommissionState == ELakesideCommissionState::Delivered;
		const ELakesideCommissionState PierState = GetPierCommissionState();
		const bool bPierSettled = PierState == ELakesideCommissionState::Delivered;
		const bool bPierMail = bPierSettled || PierState == ELakesideCommissionState::Accepted ||
			(PierState == ELakesideCommissionState::NotAccepted && bSettled);
		const ELakesideCommissionState LakeState = GetLakeHouse2CommissionState();
		const bool bLakeSettled = LakeState == ELakesideCommissionState::Delivered;
		const bool bLakeMail = bLakeSettled || LakeState == ELakesideCommissionState::Accepted ||
			(LakeState == ELakesideCommissionState::NotAccepted && bPierSettled);
		const ELakesideCommissionState WestState = GetWestStudioCommissionState();
		const bool bWestSettled = WestState == ELakesideCommissionState::Delivered;
		const bool bWestMail = bWestSettled || WestState == ELakesideCommissionState::Accepted ||
			(WestState == ELakesideCommissionState::NotAccepted && bLakeSettled);
		const ELakesideCommissionState MailState = bWestMail ? WestState : bLakeMail ? LakeState : (bPierMail ? PierState : CommissionState);
		const bool bMailSettled = bWestMail ? bWestSettled : bLakeMail ? bLakeSettled : (bPierMail ? bPierSettled : bSettled);
		const int32 MailBase = bWestMail
			? (bWestSettled && Commission ? Commission->GetLastBasePayoutById(TEXT("west_studio_warm_lights")) : ULakesideCommissionSubsystem::WestStudioReward)
			: bLakeMail
			? (bLakeSettled && Commission ? Commission->GetLastBasePayoutById(TEXT("lakehouse2_warm_lights")) : ULakesideCommissionSubsystem::LakeHouse2Reward)
			: bPierMail
			? (bPierSettled && Commission ? Commission->GetLastBasePayoutById(TEXT("pier_lighting")) : ULakesideCommissionSubsystem::PierLightingReward)
			: (bSettled && Commission ? Commission->GetLastBasePayout() : ULakesideCommissionSubsystem::BaseReward);
		const int32 MailBonus = (bWestMail || bLakeMail || bPierMail) ? 0
			: (bSettled && Commission ? Commission->GetLastBonusPayout() : ULakesideCommissionSubsystem::BonusReward);
		FString Subject = TEXT("棚屋想请你帮个忙");
		FString MailBody = TEXT("还记得咱俩钓鱼时躲雨的那间棚屋吗？门口有块板松了，地上全是泥。你有空帮我收拾一下吗？");
		FString ActionLabel;
		if (WestState == ELakesideCommissionState::Accepted)
		{
			Subject = TEXT("西岸画室暖灯");
			if (Reno && Reno->AreWestStudioTargetsDone())
			{
				MailBody = TEXT("茶炉旁的栏杆修好了，地面的污渍也擦干净了。现在交房，工钱马上转给你。");
			}
			else
			{
				const int32 WestRemaining = Reno ? Reno->GetWestStudioRemainingCount() : 2;
				MailBody = FString::Printf(TEXT("西岸画室那边的灯还亮不起来。茶炉旁的栏杆坏了，地面也留着污渍，还剩 %d 处没收拾好。都收拾利索，屋里的灯就能全亮起来。"), WestRemaining);
			}
			ActionLabel = TEXT("交房结算");
		}
		else if (bWestSettled)
		{
			Subject = TEXT("画室暖灯亮了，谢谢你");
			MailBody = TEXT("屋里的灯都亮起来了。晚上从湖对面看过去，西岸那栋画室暖融融的。工钱已经转过去了，改天一起去钓鱼。");
		}
		else if (bWestMail)
		{
			Subject = TEXT("西岸画室那几盏灯");
			MailBody = TEXT("东北湖屋那边的灯亮起来了。还有件事想请你搭把手，西岸画室的茶炉旁有处栏杆坏了，屋里地面也脏着，灯一直没法全亮起来。收拾好，工钱 ¥1150，活不重，就是得沿西岸步道走一趟。");
			ActionLabel = TEXT("答应老顾，接下委托");
		}
		else if (LakeState == ELakesideCommissionState::Accepted)
		{
			Subject = TEXT("东北湖屋暖灯");
			if (Reno && Reno->AreLakeHouse2TargetsDone())
			{
				MailBody = TEXT("壁炉旁的木板修好了，地面的污渍也擦干净了。现在交房，工钱马上转给你。");
			}
			else
			{
				const int32 LakeRemaining = Reno ? Reno->GetLakeHouse2RemainingCount() : 2;
				MailBody = FString::Printf(TEXT("东北湖屋那边的灯还亮不起来。壁炉旁的木板坏了，地面也留着污渍，还剩 %d 处没收拾好。都收拾利索，屋里的灯就能全亮起来。"), LakeRemaining);
			}
			ActionLabel = TEXT("交房结算");
		}
		else if (bLakeSettled)
		{
			Subject = TEXT("湖屋暖灯亮了，谢谢你");
			MailBody = TEXT("屋里的灯都亮起来了。晚上从湖对面看过去，东北那栋屋子暖融融的。工钱已经转过去了，改天一起去钓鱼。");
		}
		else if (bLakeMail)
		{
			Subject = TEXT("东北湖屋那几盏灯");
			MailBody = TEXT("栈桥那边的灯亮起来了。还有件事想请你搭把手，东北湖屋的壁炉旁有块木板松了，屋里地面也脏着，灯一直没法全亮起来。收拾好，工钱 ¥980，活不重，就是得去东北台地走一趟。");
			ActionLabel = TEXT("答应老顾，接下委托");
		}
		else if (PierState == ELakesideCommissionState::Accepted)
		{
			Subject = TEXT("栈桥照明修复");
			if (Reno && Reno->ArePierLampsRepaired())
			{
				MailBody = TEXT("三处灯座都修好了。湖面上的灯一亮，晚上走桥就踏实了。现在交房，工钱马上转给你。");
			}
			else
			{
				const int32 PierRemaining = Reno ? Reno->GetPierLampRemainingCount() : 3;
				MailBody = FString::Printf(TEXT("栈桥边那三盏灯座坏了，灯都亮不起来。还剩 %d 处没修好。\n\n沿着棚屋前的栈桥走，灯座一共三处，都在桥边。修好三处就能亮起来。"), PierRemaining);
			}
			ActionLabel = TEXT("交房结算");
		}
		else if (bPierSettled)
		{
			Subject = TEXT("栈桥灯亮了，谢谢你");
			MailBody = TEXT("三处灯都亮起来了，晚上湖面上能看到暖光。工钱已经转过去了，改天一起去钓鱼。");
		}
		else if (bPierMail)
		{
			Subject = TEXT("栈桥那几盏灯坏了");
			MailBody = TEXT("棚屋的工钱你已经拿到了吧。还有件事想请你搭把手，栈桥边那三盏灯座松了，晚上黑乎乎的不好走。修好三处，工钱 ¥650，活不重，就是得去对岸走一趟。");
			ActionLabel = TEXT("答应老顾，接下委托");
		}
		else if (CommissionState == ELakesideCommissionState::Delivered)
		{
			Subject = TEXT("棚屋已交房，工钱已到账");
			MailBody = FString::Printf(TEXT("棚屋已经收拾好了，谢谢你。下回我带鱼竿。工钱已经打进账户，湖对面的灯我给你留着。"));
		}
		else if (CommissionState == ELakesideCommissionState::Accepted)
		{
			if (Reno && Reno->AreShedErrandsDone())
			{
				MailBody = Reno->AreHomeErrandsDone()
					? TEXT("棚屋和小屋都收拾利索了。现在交房，基础工钱和讲究奖金一起转给你。")
					: FString::Printf(TEXT("棚屋已经收拾好了。小屋还剩 %d 件家务。现在交房只拿基础工钱，交房后不再补发奖金。先把家务做完再交房，能多拿 ¥%d 讲究奖金。"), Reno->GetHomeRemainingCount(), ULakesideCommissionSubsystem::BonusReward);
				ActionLabel = TEXT("交房结算");
			}
			else
			{
				MailBody += TEXT("\n\n你已答应帮老顾修棚屋。沿着小屋往湖边的栈桥走，棚屋就在岸边。");
			}
		}
		else
		{
			ActionLabel = TEXT("答应老顾，接下委托");
		}

		Main->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
		[
			SNew(SBorder)
			.BorderImage(BrushDesktopCard.Get())
			.Padding(18.0f)
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 14.0f, 0.0f)
				[
					SNew(SBox).WidthOverride(42.0f).HeightOverride(42.0f)
					[
						SNew(SBorder)
						.BorderImage(BrushAvatarCircle.Get())
						.HAlign(HAlign_Center)
						.VAlign(VAlign_Center)
						[
							SNew(STextBlock)
							.Font(FCoreStyle::GetDefaultFontStyle("Bold", 16))
							.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
							.Text(FText::FromString(TEXT("顾")))
						]
					]
				]
				+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
				[
					SNew(SVerticalBox)
					+ SVerticalBox::Slot().AutoHeight()
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Bold", 17))
						.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
						.Text(FText::FromString(Subject))
					]
					+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 3.0f, 0.0f, 0.0f)
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
						.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
						.Text(FText::FromString(TEXT("发件人 老顾")))
					]
				]
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
				[
					BuildPillBadge(
						MailState == ELakesideCommissionState::NotAccepted ? TEXT("待接单") :
						(MailState == ELakesideCommissionState::Accepted ? TEXT("进行中") : TEXT("已交房")),
						MailState == ELakesideCommissionState::Delivered ? LakesideUI::AccentMint : LakesideUI::AccentAmber,
						MailState == ELakesideCommissionState::Delivered ? LakesideUI::AccentMint : LakesideUI::AccentAmber, 11)
				]
			]
		];

		Main->AddSlot().FillHeight(1.0f).Padding(0.0f, 0.0f, 0.0f, 14.0f)
		[
			SNew(SBorder)
			.BorderImage(BrushDesktopCard.Get())
			.Padding(22.0f)
			[
				SNew(SVerticalBox)
				+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 18.0f)
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 15))
					.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
					.WrapTextAt(680.0f)
					.LineHeightPercentage(1.38f)
					.Text(FText::FromString(MailBody))
				]
				+ SVerticalBox::Slot().AutoHeight()
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 12.0f, 0.0f)
					[
						SNew(SBorder)
						.BorderImage(BrushPillMint.Get())
						.Padding(FMargin(14.0f, 10.0f))
						[
							SNew(SVerticalBox)
							+ SVerticalBox::Slot().AutoHeight()
							[
								SNew(STextBlock)
								.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
								.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
								.Text(FText::FromString(bMailSettled ? TEXT("实发工钱") : TEXT("基础工钱")))
							]
							+ SVerticalBox::Slot().AutoHeight()
							[
								SNew(STextBlock)
								.Font(FCoreStyle::GetDefaultFontStyle("Bold", 18))
								.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
								.Text(FText::FromString(FString::Printf(TEXT("¥%d"), MailBase)))
							]
						]
					]
					+ SHorizontalBox::Slot().AutoWidth()
					[
						SNew(SBorder)
						.BorderImage(BrushPillAmber.Get())
						.Visibility((bPierMail || bLakeMail || bWestMail) ? EVisibility::Collapsed : EVisibility::Visible)
						.Padding(FMargin(14.0f, 10.0f))
						[
							SNew(SVerticalBox)
							+ SVerticalBox::Slot().AutoHeight()
							[
								SNew(STextBlock)
								.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
								.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
								.Text(FText::FromString(bSettled ? TEXT("实发奖金") : TEXT("讲究奖金")))
							]
							+ SVerticalBox::Slot().AutoHeight()
							[
								SNew(STextBlock)
								.Font(FCoreStyle::GetDefaultFontStyle("Bold", 18))
								.ColorAndOpacity(FSlateColor(LakesideUI::AccentAmber))
								.Text(FText::FromString(FString::Printf(TEXT("¥%d"), MailBonus)))
							]
						]
					]
				]
			]
		];

		if (bMailSettled)
		{
			Main->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Bold", 18))
				.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
				.Text(FText::FromString(FString::Printf(TEXT("本次到账 ¥%d"), MailBase + MailBonus)))
			];
			const FString SettlementDetail = bWestSettled
				? FString(TEXT("西岸画室的灯已经全亮了，晚上从小屋这边能看见对岸的暖光"))
				: bLakeSettled
				? FString(TEXT("东北湖屋的灯已经全亮了，晚上从小屋这边能看见对岸的暖光"))
				: bPierSettled
				? FString(TEXT("栈桥三盏灯已经常亮了，晚上从小屋这边能看到湖对面的暖光"))
				: ((MailBonus > 0
					? FString(TEXT("小屋也收拾好了，讲究奖金已发放"))
					: FString(TEXT("交房时小屋还有家务未完成，本次没有讲究奖金")))
					+ TEXT("\n拖把和修补锤已升到二级，擦洗和敲钉更快了\n回家看看湖对面，棚屋的灯已经亮了"));
			Main->AddSlot().AutoHeight()
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
				.WrapTextAt(680.0f)
				.LineHeightPercentage(1.35f)
				.Text(FText::FromString(SettlementDetail))
			];
		}
		if (!ActionLabel.IsEmpty())
		{
			Main->AddSlot().AutoHeight().HAlign(HAlign_Left)
			[
				BuildActionButton(ActionLabel, LakesideUI::AccentMint, LakesideUI::TextPrimary, [WeakHud]() { if (WeakHud.IsValid()) WeakHud->Respond(); }, 14, FMargin(22.0f, 11.0f))
			];
		}
	}
	else if (OsPage == 1)
	{
		// Two-column Commissions / Quest Board
		auto BuildZoneCard = [this, Reno](const FString& Title, bool bShed) -> TSharedRef<SWidget>
		{
			int32 DoneCount = 0;
			int32 PendingCount = 0;
			TSharedRef<SVerticalBox> Items = SNew(SVerticalBox);
			if (Reno)
			{
				for (const auto& Task : Reno->GetErrands())
				{
					if (Task.bPierLamp || Task.bLakeHouse2 || Task.bWestStudio || Task.bShed != bShed || Task.bDone) continue;
					PendingCount++;
					Items->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 6.0f)
					[
						BuildObjectiveRow(Task.Action, Task.Hint, false, PendingCount == 1, 280.0f)
					];
				}
				for (const auto& Task : Reno->GetErrands())
				{
					if (Task.bPierLamp || Task.bLakeHouse2 || Task.bWestStudio || Task.bShed != bShed || !Task.bDone) continue;
					DoneCount++;
					Items->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 5.0f)
					[
						BuildObjectiveRow(Task.Action, FString(), true, false, 280.0f)
					];
				}
			}
			const int32 Total = DoneCount + PendingCount;
			const float Ratio = Total > 0 ? static_cast<float>(DoneCount) / static_cast<float>(Total) : 1.0f;

			return SNew(SBorder)
				.BorderImage(BrushDesktopCard.Get())
				.Padding(16.0f)
				[
					SNew(SVerticalBox)
					+ SVerticalBox::Slot().AutoHeight()
					[
						SNew(SHorizontalBox)
						+ SHorizontalBox::Slot().FillWidth(1.0f)
						[
							SNew(STextBlock)
							.Font(FCoreStyle::GetDefaultFontStyle("Bold", 15))
							.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
							.Text(FText::FromString(Title))
						]
						+ SHorizontalBox::Slot().AutoWidth()
						[
							BuildPillBadge(PendingCount == 0 ? TEXT("已全部完成") : FString::Printf(TEXT("还剩 %d 件"), PendingCount),
								PendingCount == 0 ? LakesideUI::AccentMint : LakesideUI::AccentAmber,
								PendingCount == 0 ? LakesideUI::AccentMint : LakesideUI::AccentAmber, 11)
						]
					]
					+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 8.0f, 0.0f, 12.0f)
					[
						BuildProgressBar(Ratio, PendingCount == 0 ? LakesideUI::AccentMint : LakesideUI::AccentAmber, 6.0f)
					]
					+ SVerticalBox::Slot().FillHeight(1.0f)
					[
						SNew(SScrollBox)
						+ SScrollBox::Slot()
						[
							Items
						]
					]
				];
		};

		Main->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
		[
			SNew(STextBlock)
			.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
			.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
			.Text(FText::FromString(
				GetCommissionNextAction(true)))
		];

		if (Reno && (GetPierCommissionState() == ELakesideCommissionState::Accepted ||
			(GetPierCommissionState() == ELakesideCommissionState::NotAccepted &&
			 CommissionState == ELakesideCommissionState::Delivered)))
		{
			const int32 PierRemaining = Reno->GetPierLampRemainingCount();
			const int32 PierDone = Reno->GetPierLampTotalCount() - PierRemaining;
			Main->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
				.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
				.Text(FText::FromString(FString::Printf(
					TEXT("栈桥灯座已修好 %d 处，还剩 %d 处"), PierDone, PierRemaining)))
			];
		}

		if (Reno && (GetLakeHouse2CommissionState() == ELakesideCommissionState::Accepted ||
			(GetLakeHouse2CommissionState() == ELakesideCommissionState::NotAccepted &&
				GetPierCommissionState() == ELakesideCommissionState::Delivered)))
		{
			Main->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
				.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
				.Text(FText::FromString(FString::Printf(
					TEXT("东北湖屋还剩 %d 处没收拾好"), Reno->GetLakeHouse2RemainingCount())))
			];
		}

		if (Reno && (GetWestStudioCommissionState() == ELakesideCommissionState::Accepted ||
			(GetWestStudioCommissionState() == ELakesideCommissionState::NotAccepted &&
				GetLakeHouse2CommissionState() == ELakesideCommissionState::Delivered)))
		{
			Main->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
				.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
				.Text(FText::FromString(FString::Printf(
					TEXT("西岸画室还剩 %d 处没收拾好"), Reno->GetWestStudioRemainingCount())))
			];
		}

		Main->AddSlot().FillHeight(1.0f)
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(0.0f, 0.0f, 8.0f, 0.0f)
			[
				BuildZoneCard(TEXT("小屋家务"), false)
			]
			+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(8.0f, 0.0f, 0.0f, 0.0f)
			[
				BuildZoneCard(TEXT("栈桥棚屋"), true)
			]
		];
	}
	else if (OsPage == 2)
	{
		// Furniture Shop Card Grid
		TSharedRef<SUniformGridPanel> Grid = SNew(SUniformGridPanel).SlotPadding(FMargin(6.0f));
		if (Reno)
		{
			const TArray<FLakesideFurnitureItem>& Catalog = Reno->GetFurnitureCatalog();
			for (int32 i = 0; i < Catalog.Num(); ++i)
			{
				const FLakesideFurnitureItem& Item = Catalog[i];
				const bool bCanBuy = Balance >= Item.Price;
				Grid->AddSlot(i % 3, i / 3)
				[
					SNew(SBorder)
					.BorderImage(BrushDesktopCard.Get())
					.Padding(10.0f)
					[
						SNew(SVerticalBox)
						+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 6.0f)
						[
							SNew(SBox).HeightOverride(36.0f)
							[
								SNew(SBorder)
								.BorderImage(BrushProgressFill.Get())
								.BorderBackgroundColor(Item.Tint)
							]
						]
						+ SVerticalBox::Slot().AutoHeight()
						[
							SNew(STextBlock)
							.Font(FCoreStyle::GetDefaultFontStyle("Bold", 15))
							.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
							.Text(Item.DisplayName)
						]
						+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 4.0f, 0.0f, 0.0f)
						[
							SNew(SHorizontalBox)
							+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
							[
								SNew(STextBlock)
								.Font(FCoreStyle::GetDefaultFontStyle("Bold", 16))
								.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
								.Text(FText::FromString(FString::Printf(TEXT("¥%d"), Item.Price)))
							]
							+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
							[
								BuildPillBadge(bCanBuy ? TEXT("余额够") : FString::Printf(TEXT("差 ¥%d"), Item.Price - Balance),
									bCanBuy ? LakesideUI::AccentMint : LakesideUI::AccentAmber,
									bCanBuy ? LakesideUI::AccentMint : LakesideUI::AccentAmber, 10)
							]
						]
					]
				];
			}
		}

		Main->AddSlot().FillHeight(1.0f)
		[
			SNew(SScrollBox)
			+ SScrollBox::Slot()[Grid]
		];

		Main->AddSlot().AutoHeight().Padding(0.0f, 10.0f, 0.0f, 0.0f)
		[
			SNew(SBorder)
			.BorderImage(BrushDesktopCard.Get())
			.Padding(FMargin(14.0f, 10.0f))
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
				.Text(FText::FromString(FString::Printf(TEXT("家里已摆 %d 件家具\n关电脑按 5 拿工具，Tab 选家具，左键购买摆放"), GetOwnedFurnitureCount())))
			]
		];
	}
	else if (OsPage == 3)
	{
		// Finance KPI grid
		auto MakeKpiCard = [this](const FString& Label, const FString& Value, const FLinearColor& ValueColor) -> TSharedRef<SWidget>
		{
			return SNew(SBorder)
				.BorderImage(BrushDesktopCard.Get())
				.Padding(18.0f)
				[
					SNew(SVerticalBox)
					+ SVerticalBox::Slot().AutoHeight()
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
						.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
						.Text(FText::FromString(Label))
					]
					+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 8.0f, 0.0f, 0.0f)
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Bold", 22))
						.ColorAndOpacity(FSlateColor(ValueColor))
						.Text(FText::FromString(Value))
					]
				];
		};

		const FString CommissionLine = CommissionState == ELakesideCommissionState::NotAccepted
			? TEXT("还没接")
			: (CommissionState == ELakesideCommissionState::Accepted ? TEXT("进行中") : TEXT("已交房"));
		const int32 LastBase = Commission ? Commission->GetLastBasePayout() : 0;
		const int32 LastBonus = Commission ? Commission->GetLastBonusPayout() : 0;

		TSharedRef<SUniformGridPanel> Kpis = SNew(SUniformGridPanel).SlotPadding(FMargin(8.0f));
		Kpis->AddSlot(0, 0)[ MakeKpiCard(TEXT("当前余额"), FString::Printf(TEXT("¥%d"), Balance), LakesideUI::AccentMint) ];
		Kpis->AddSlot(1, 0)[ MakeKpiCard(TEXT("工具等级"), GetToolLevel() >= 2 ? TEXT("二级") : TEXT("一级"), LakesideUI::AccentSky) ];
		Kpis->AddSlot(2, 0)[ MakeKpiCard(TEXT("委托状态"), CommissionLine, LakesideUI::AccentAmber) ];
		Kpis->AddSlot(0, 1)[ MakeKpiCard(TEXT("已购家具"), FString::Printf(TEXT("%d 件"), GetOwnedFurnitureCount()), LakesideUI::TextPrimary) ];
		Kpis->AddSlot(1, 1)[ MakeKpiCard(TEXT("上次基础工钱"), FString::Printf(TEXT("¥%d"), LastBase), LakesideUI::AccentMint) ];
		Kpis->AddSlot(2, 1)[ MakeKpiCard(TEXT("上次讲究奖金"), FString::Printf(TEXT("¥%d"), LastBonus), LakesideUI::AccentAmber) ];

		Main->AddSlot().FillHeight(1.0f)
		[
			Kpis
		];

		Main->AddSlot().AutoHeight().Padding(0.0f, 10.0f, 0.0f, 0.0f)
		[
			SNew(SBorder)
			.BorderImage(BrushDesktopCard.Get())
			.Padding(FMargin(14.0f, 10.0f))
			[
				SNew(STextBlock)
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
				.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
				.Text(FText::FromString(TEXT("家具在屋里按 X 收起会全额退款，买错了不用担心")))
			]
		];
	}
	else if (OsPage == 4)
	{
		// Display Settings page (brightness, contrast, time-of-day)
		const float BrightnessEV = TimeSub ? TimeSub->GetBrightnessOffsetEV() : 0.0f;
		const float Contrast = TimeSub ? TimeSub->GetContrastScale() : 1.04f;
		const float BrightRatio = (BrightnessEV - (-1.5f)) / 2.5f;
		const float ContrastRatio = (Contrast - 0.90f) / 0.30f;
		const ELakesideTimePreset Preset = TimeSub ? TimeSub->GetCurrentPreset() : ELakesideTimePreset::Day;

		FString BrightLabel = TEXT("标准");
		if (BrightnessEV <= -0.15f) BrightLabel = FString::Printf(TEXT("偏暗 %d"), FMath::RoundToInt(BrightnessEV * 10.0f));
		else if (BrightnessEV >= 0.15f) BrightLabel = FString::Printf(TEXT("偏亮 +%d"), FMath::RoundToInt(BrightnessEV * 10.0f));

		Main->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
		[
			SNew(SBorder)
			.BorderImage(BrushDesktopCard.Get())
			.Padding(18.0f)
			[
				SNew(SVerticalBox)
				+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 10.0f)
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Bold", 15))
						.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
						.Text(FText::FromString(TEXT("画面亮度")))
					]
					+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
					[
						BuildPillBadge(BrightLabel, LakesideUI::AccentAmber, LakesideUI::AccentAmber, 12)
					]
				]
				+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
				[
					BuildProgressBar(BrightRatio, LakesideUI::AccentAmber, 8.0f)
				]
				+ SVerticalBox::Slot().AutoHeight()
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 10.0f, 0.0f)
					[
						BuildActionButton(TEXT("调暗一点"), LakesideUI::BgCard, LakesideUI::TextPrimary, [WeakTime]() { if (WeakTime.IsValid()) WeakTime->AdjustBrightness(-0.15f); }, 12, FMargin(16.0f, 8.0f))
					]
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 10.0f, 0.0f)
					[
						BuildActionButton(TEXT("调亮一点"), LakesideUI::BgCard, LakesideUI::TextPrimary, [WeakTime]() { if (WeakTime.IsValid()) WeakTime->AdjustBrightness(0.15f); }, 12, FMargin(16.0f, 8.0f))
					]
					+ SHorizontalBox::Slot().AutoWidth()
					[
						BuildActionButton(TEXT("恢复默认"), LakesideUI::BgCard, LakesideUI::TextSecondary, [WeakTime]() { if (WeakTime.IsValid()) WeakTime->ResetDisplaySettings(); }, 12, FMargin(16.0f, 8.0f))
					]
				]
			]
		];

		Main->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
		[
			SNew(SBorder)
			.BorderImage(BrushDesktopCard.Get())
			.Padding(18.0f)
			[
				SNew(SVerticalBox)
				+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 10.0f)
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Bold", 15))
						.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
						.Text(FText::FromString(TEXT("画面对比度")))
					]
					+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
					[
						BuildPillBadge(FString::Printf(TEXT("%d%%"), FMath::RoundToInt(Contrast * 100.0f)), LakesideUI::AccentSky, LakesideUI::AccentSky, 12)
					]
				]
				+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
				[
					BuildProgressBar(ContrastRatio, LakesideUI::AccentSky, 8.0f)
				]
				+ SVerticalBox::Slot().AutoHeight()
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 10.0f, 0.0f)
					[
						BuildActionButton(TEXT("柔和一点"), LakesideUI::BgCard, LakesideUI::TextPrimary, [WeakTime]() { if (WeakTime.IsValid()) WeakTime->AdjustContrast(-0.04f); }, 12, FMargin(16.0f, 8.0f))
					]
					+ SHorizontalBox::Slot().AutoWidth()
					[
						BuildActionButton(TEXT("通透一点"), LakesideUI::BgCard, LakesideUI::TextPrimary, [WeakTime]() { if (WeakTime.IsValid()) WeakTime->AdjustContrast(0.04f); }, 12, FMargin(16.0f, 8.0f))
					]
				]
			]
		];

		Main->AddSlot().AutoHeight()
		[
			SNew(SBorder)
			.BorderImage(BrushDesktopCard.Get())
			.Padding(18.0f)
			[
				SNew(SVerticalBox)
				+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 10.0f)
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Bold", 15))
					.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
					.Text(FText::FromString(TEXT("当前时段")))
				]
				+ SVerticalBox::Slot().AutoHeight()
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 10.0f, 0.0f)
					[
						BuildActionButton(TEXT("白天"), Preset == ELakesideTimePreset::Day ? LakesideUI::AccentMint : LakesideUI::BgCard, LakesideUI::TextPrimary, [WeakTime]() { if (WeakTime.IsValid()) WeakTime->ApplyPreset(ELakesideTimePreset::Day); }, 13, FMargin(18.0f, 9.0f))
					]
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 10.0f, 0.0f)
					[
						BuildActionButton(TEXT("黄昏"), Preset == ELakesideTimePreset::Dusk ? LakesideUI::AccentMint : LakesideUI::BgCard, LakesideUI::TextPrimary, [WeakTime]() { if (WeakTime.IsValid()) WeakTime->ApplyPreset(ELakesideTimePreset::Dusk); }, 13, FMargin(18.0f, 9.0f))
					]
					+ SHorizontalBox::Slot().AutoWidth()
					[
						BuildActionButton(TEXT("蓝调暮夜"), Preset == ELakesideTimePreset::BlueHour ? LakesideUI::AccentMint : LakesideUI::BgCard, LakesideUI::TextPrimary, [WeakTime]() { if (WeakTime.IsValid()) WeakTime->ApplyPreset(ELakesideTimePreset::BlueHour); }, 13, FMargin(18.0f, 9.0f))
					]
				]
			]
		];
	}
	else if (OsPage == 5)
	{
		// Saves page: start a new slot, switch slots, delete old slots.
		ULakesideSaveGameSubsystem* SaveSub = BoundSaveSubsystem.Get();

		Main->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)
		[
			SNew(SBorder)
			.BorderImage(BrushDesktopCard.Get())
			.Padding(16.0f)
			[
				SNew(SVerticalBox)
				+ SVerticalBox::Slot().AutoHeight()
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Bold", 15))
						.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
						.Text(FText::FromString(bPendingNewSaveSlot ? TEXT("确认开新档") : TEXT("新的存档")))
					]
					+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
					[
						SNew(SBox).Visibility(bPendingNewSaveSlot ? EVisibility::Collapsed : EVisibility::Visible)
						[
							BuildActionButton(TEXT("开新档"), LakesideUI::AccentMint, LakesideUI::TextPrimary, [WeakHud]() { if (WeakHud.IsValid()) WeakHud->RequestNewSaveSlot(); }, 13, FMargin(18.0f, 9.0f))
						]
					]
				]
				+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 6.0f, 0.0f, 0.0f)
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
					.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
					.Text(FText::FromString(TEXT("开新档会先保存当前进度，再进入全新开局")))
				]
				+ SVerticalBox::Slot().AutoHeight().Padding(0.0f, 10.0f, 0.0f, 0.0f)
				[
					SNew(SBox).Visibility(bPendingNewSaveSlot ? EVisibility::Visible : EVisibility::Collapsed)
					[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 10.0f, 0.0f)
					[
						BuildActionButton(TEXT("确认开新档"), LakesideUI::AccentMint, LakesideUI::TextPrimary, [WeakHud]() { if (WeakHud.IsValid()) WeakHud->ConfirmNewSaveSlot(); }, 13, FMargin(18.0f, 9.0f))
					]
					+ SHorizontalBox::Slot().AutoWidth()
					[
						BuildActionButton(TEXT("取消"), LakesideUI::BgCard, LakesideUI::TextPrimary, [WeakHud]() { if (WeakHud.IsValid()) WeakHud->CancelSaveSlotAction(); }, 13, FMargin(18.0f, 9.0f))
					]
					]
				]
			]
		];

		if (SaveSub)
		{
			const TArray<FLakesideSaveSlotSummary> Slots = SaveSub->ListSaveSlots();
			if (Slots.Num() == 0)
			{
				Main->AddSlot().AutoHeight()
				[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
					.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
					.Text(FText::FromString(TEXT("还没有存档记录")))
				];
			}
			for (const FLakesideSaveSlotSummary& Summary : Slots)
			{
				const FString SlotName = Summary.SlotName;
				const bool bPendingDelete = (PendingDeleteSaveSlot == SlotName);
				TSharedRef<SVerticalBox> CardBody = SNew(SVerticalBox);
				CardBody->AddSlot().AutoHeight()
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
					[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Bold", 16))
						.ColorAndOpacity(FSlateColor(LakesideUI::TextPrimary))
						.Text(FText::FromString(Summary.DisplayName))
					]
					+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
					[
						SNew(SBox).Visibility(Summary.bIsCurrent ? EVisibility::Visible : EVisibility::Collapsed)
						[
							BuildPillBadge(TEXT("当前使用中"), LakesideUI::AccentMint, LakesideUI::AccentMint, 11)
						]
					]
				];
				CardBody->AddSlot().AutoHeight().Padding(0.0f, 6.0f, 0.0f, 0.0f)
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 18.0f, 0.0f)
					[
						SNew(SBox).Visibility(Summary.bIsCorrupt ? EVisibility::Collapsed : EVisibility::Visible)
						[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Bold", 15))
						.ColorAndOpacity(FSlateColor(LakesideUI::AccentMint))
						.Text(FText::FromString(FString::Printf(TEXT("¥%d"), Summary.Balance)))
						]
					]
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 18.0f, 0.0f)
					[
						SNew(SBox).Visibility(Summary.bIsCorrupt ? EVisibility::Collapsed : EVisibility::Visible)
						[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
						.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
						.Text(FText::FromString(FString::Printf(TEXT("已完成 %d 单"), Summary.DeliveredCommissionCount)))
						]
					]
					+ SHorizontalBox::Slot().AutoWidth()
					[
						SNew(SBox).Visibility(Summary.bIsCorrupt ? EVisibility::Visible : EVisibility::Collapsed)
						[
						SNew(STextBlock)
						.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
						.ColorAndOpacity(FSlateColor(LakesideUI::AccentRed))
						.Text(FText::FromString(TEXT("这个存档读不出来了")))
						]
					]
				];
				CardBody->AddSlot().AutoHeight().Padding(0.0f, 4.0f, 0.0f, 0.0f)
				[
					SNew(SBox).Visibility(Summary.bIsCorrupt ? EVisibility::Collapsed : EVisibility::Visible)
					[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
					.ColorAndOpacity(FSlateColor(LakesideUI::TextMuted))
					.Text(FText::FromString(Summary.LastSavedText))
					]
				];
				CardBody->AddSlot().AutoHeight().Padding(0.0f, 8.0f, 0.0f, 0.0f)
				[
					SNew(SBox).Visibility(Summary.bIsCurrent ? EVisibility::Visible : EVisibility::Collapsed)
					[
					SNew(STextBlock)
					.Font(FCoreStyle::GetDefaultFontStyle("Regular", 12))
					.ColorAndOpacity(FSlateColor(LakesideUI::TextMuted))
					.Text(FText::FromString(TEXT("当前正在使用这个存档")))
					]
				];
				CardBody->AddSlot().AutoHeight().Padding(0.0f, 10.0f, 0.0f, 0.0f)
				[
					SNew(SBox).Visibility(Summary.bIsCurrent ? EVisibility::Collapsed : EVisibility::Visible)
					[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 10.0f, 0.0f)
					[
						SNew(SBox).Visibility((!Summary.bIsCorrupt && !bPendingDelete) ? EVisibility::Visible : EVisibility::Collapsed)
						[
						BuildActionButton(TEXT("读取"), LakesideUI::AccentMint, LakesideUI::TextPrimary, [WeakHud, SlotName]() { if (WeakHud.IsValid()) WeakHud->SwitchSaveSlot(SlotName); }, 13, FMargin(18.0f, 9.0f))
						]
					]
					+ SHorizontalBox::Slot().AutoWidth()
					[
						SNew(SBox).Visibility(bPendingDelete ? EVisibility::Collapsed : EVisibility::Visible)
						[
						BuildActionButton(TEXT("删除"), LakesideUI::BgCard, LakesideUI::TextPrimary, [WeakHud, SlotName]() { if (WeakHud.IsValid()) WeakHud->RequestDeleteSaveSlot(SlotName); }, 13, FMargin(18.0f, 9.0f))
						]
					]
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 10.0f, 0.0f)
					[
						SNew(SBox).Visibility(bPendingDelete ? EVisibility::Visible : EVisibility::Collapsed)
						[
						BuildActionButton(TEXT("确认删除"), LakesideUI::AccentRed, LakesideUI::TextPrimary, [WeakHud, SlotName]() { if (WeakHud.IsValid()) WeakHud->ConfirmDeleteSaveSlot(SlotName); }, 13, FMargin(18.0f, 9.0f))
						]
					]
					+ SHorizontalBox::Slot().AutoWidth()
					[
						SNew(SBox).Visibility(bPendingDelete ? EVisibility::Visible : EVisibility::Collapsed)
						[
						BuildActionButton(TEXT("取消"), LakesideUI::BgCard, LakesideUI::TextPrimary, [WeakHud]() { if (WeakHud.IsValid()) WeakHud->CancelSaveSlotAction(); }, 13, FMargin(18.0f, 9.0f))
						]
					]
					]
				];

				Main->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 10.0f)
				[
					SNew(SBorder)
					.BorderImage(BrushDesktopCard.Get())
					.Padding(16.0f)
					[
						CardBody
					]
				];
			}
		}
	}

	TSharedRef<SWidget> MainContent = Main;
	if (OsPage == 0 || OsPage == 5)
	{
		MainContent = SNew(SScrollBox)
			+ SScrollBox::Slot()[Main];
	}

	return SNew(SBox)
		.WidthOverride(1040.0f)
		.HeightOverride(640.0f)
		[
			SNew(SBorder)
			.BorderImage(BrushDesktopFrame.Get())
			.Padding(0.0f)
			[
				SNew(SVerticalBox)
				// Title bar
				+ SVerticalBox::Slot().AutoHeight()
				[
					SNew(SBorder)
					.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
					.BorderBackgroundColor(LakesideUI::BgTitleBar)
					.Padding(FMargin(18.0f, 12.0f))
					[
						SNew(SHorizontalBox)
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 7.0f, 0.0f)
						[
							SNew(SBox).WidthOverride(11.0f).HeightOverride(11.0f)
							[
								SNew(SBorder).BorderImage(BrushDotSolid.Get()).BorderBackgroundColor(LakesideUI::AccentRed)
							]
						]
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 7.0f, 0.0f)
						[
							SNew(SBox).WidthOverride(11.0f).HeightOverride(11.0f)
							[
								SNew(SBorder).BorderImage(BrushDotSolid.Get()).BorderBackgroundColor(LakesideUI::AccentAmber)
							]
						]
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 14.0f, 0.0f)
						[
							SNew(SBox).WidthOverride(11.0f).HeightOverride(11.0f)
							[
								SNew(SBorder).BorderImage(BrushDotSolid.Get()).BorderBackgroundColor(LakesideUI::AccentMint)
							]
						]
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 12.0f, 0.0f)
						[
							SNew(STextBlock)
							.Font(FCoreStyle::GetDefaultFontStyle("Bold", 15))
							.ColorAndOpacity(FSlateColor(LakesideUI::AccentSky))
							.Text(FText::FromString(TEXT("Lakeside OS")))
						]
						+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
						[
							SNew(STextBlock)
							.Font(FCoreStyle::GetDefaultFontStyle("Regular", 13))
							.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
							.Text(FText::FromString(PageNames[FMath::Clamp(OsPage, 0, 5)]))
						]
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 10.0f, 0.0f)
						[
							BuildPillBadge(GetCurrentTimePresetName().ToString(), LakesideUI::AccentSky, LakesideUI::AccentSky, 11)
						]
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
						[
							BuildActionButton(TEXT("关闭"), LakesideUI::BgCard, LakesideUI::TextSecondary, [WeakHud]() { if (WeakHud.IsValid()) WeakHud->CloseDevice(); }, 11, FMargin(12.0f, 5.0f))
						]
					]
				]
				// Body: sidebar + main content
				+ SVerticalBox::Slot().FillHeight(1.0f).Padding(18.0f)
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth().Padding(0.0f, 0.0f, 16.0f, 0.0f)
					[
						SNew(SBox).WidthOverride(170.0f)
						[
							SNew(SBorder)
							.BorderImage(BrushDesktopSidebar.Get())
							.Padding(12.0f)
							[
								SideNav
							]
						]
					]
					+ SHorizontalBox::Slot().FillWidth(1.0f)
					[
						MainContent
					]
				]
				// Bottom taskbar
				+ SVerticalBox::Slot().AutoHeight()
				[
					SNew(SBorder)
					.BorderImage(FCoreStyle::Get().GetBrush("WhiteBrush"))
					.BorderBackgroundColor(LakesideUI::BgTitleBar)
					.Padding(FMargin(18.0f, 9.0f))
					[
						SNew(SHorizontalBox)
						+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
						[
							SNew(STextBlock)
							.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
							.ColorAndOpacity(FSlateColor(LakesideUI::TextMuted))
							.Text(FText::FromString(TEXT("点击左栏切换页面，也可按 Tab 换页")))
						]
						+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
						[
							SNew(STextBlock)
							.Font(FCoreStyle::GetDefaultFontStyle("Regular", 11))
							.ColorAndOpacity(FSlateColor(LakesideUI::TextSecondary))
							.Text(FText::FromString(TEXT("按 Esc 或 F 离开电脑")))
						]
					]
				]
			]
		];
}

void ALakesideHUD::HandleRenovationToast(FText Message, float DurationSeconds)
{
	ShowNote(Message, DurationSeconds);
}
