#pragma once

#include "CoreMinimal.h"
#include "UObject/Interface.h"
#include "LakesideInteractable.generated.h"

class ALakesideCharacter;

UINTERFACE(MinimalAPI, Blueprintable)
class ULakesideInteractable : public UInterface
{
	GENERATED_BODY()
};

/**
 * Common interaction contract for doors, light switches, seats, desks, and renovation targets.
 */
class LAKESIDECOTTAGEUE_API ILakesideInteractable
{
	GENERATED_BODY()

public:
	/** Short player-facing action label without punctuation or AI separators (e.g. "E 开门"). */
	UFUNCTION(BlueprintNativeEvent, BlueprintCallable, Category = "Lakeside|Interaction")
	FText GetInteractPrompt(ALakesideCharacter* Interactor) const;

	/** Whether this actor can currently be interacted with. */
	UFUNCTION(BlueprintNativeEvent, BlueprintCallable, Category = "Lakeside|Interaction")
	bool CanInteract(ALakesideCharacter* Interactor) const;

	/** Trigger the interaction action. */
	UFUNCTION(BlueprintNativeEvent, BlueprintCallable, Category = "Lakeside|Interaction")
	void Interact(ALakesideCharacter* Interactor);
};
