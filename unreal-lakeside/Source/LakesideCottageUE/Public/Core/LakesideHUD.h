#pragma once

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "LakesideHUD.generated.h"

class SWidget;
class STextBlock;
class SBorder;
class ULakesideInteractComponent;

/**
 * Minimal Slate-based HUD (center micro-dot + short action prompt with native CJK fallback).
 * Driven purely by delegates from ULakesideInteractComponent (no Tick polling).
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideHUD : public AHUD
{
	GENERATED_BODY()

protected:
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

private:
	void TryBindToPawn();
	void BuildSlateHUD();
	void RemoveSlateHUD();

	UFUNCTION()
	void HandlePromptChanged(bool bHasPrompt, FText PromptText);

	TSharedPtr<SWidget> RootOverlay;
	TSharedPtr<SBorder> PromptPill;
	TSharedPtr<STextBlock> PromptLabel;

	TWeakObjectPtr<ULakesideInteractComponent> BoundInteractComp;
	FTimerHandle BindRetryTimer;
};
