#include "Core/LakesideHUD.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "Player/LakesideCharacter.h"
#include "Player/LakesideInteractComponent.h"
#include "Styling/CoreStyle.h"
#include "TimerManager.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"

void ALakesideHUD::BeginPlay()
{
	Super::BeginPlay();
	BuildSlateHUD();
	TryBindToPawn();

	if (!BoundInteractComp.IsValid())
	{
		if (UWorld* World = GetWorld())
		{
			World->GetTimerManager().SetTimer(
				BindRetryTimer, this, &ALakesideHUD::TryBindToPawn, 0.2f, true);
		}
	}
}

void ALakesideHUD::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	if (UWorld* World = GetWorld())
	{
		World->GetTimerManager().ClearTimer(BindRetryTimer);
	}

	if (ULakesideInteractComponent* Comp = BoundInteractComp.Get())
	{
		Comp->OnPromptChanged.RemoveDynamic(this, &ALakesideHUD::HandlePromptChanged);
	}
	BoundInteractComp.Reset();

	RemoveSlateHUD();
	Super::EndPlay(EndPlayReason);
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

	if (UWorld* World = GetWorld())
	{
		World->GetTimerManager().ClearTimer(BindRetryTimer);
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
