#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "LakesideInteractComponent.generated.h"

class ALakesideCharacter;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FOnInteractPromptChanged, bool, bHasPrompt, FText, PromptText);

/**
 * First-person camera raycast detector driving interaction prompts and E-key actions.
 */
UCLASS(ClassGroup = (Lakeside), meta = (BlueprintSpawnableComponent))
class LAKESIDECOTTAGEUE_API ULakesideInteractComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	ULakesideInteractComponent();

	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Interaction")
	bool TryInteract();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Interaction")
	AActor* GetFocusedActor() const { return FocusedActor.Get(); }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Interaction")
	FText GetFocusedPrompt() const { return CurrentPrompt; }

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Interaction")
	FOnInteractPromptChanged OnPromptChanged;

	/** Maximum interaction reach in cm from the player's camera. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Interaction", meta = (ClampMin = "50.0"))
	float InteractDistance = 280.0f;

protected:
	virtual void BeginPlay() override;

private:
	void UpdateFocus();
	void SetPrompt(AActor* NewActor, const FText& NewPrompt);

	UPROPERTY(Transient)
	TObjectPtr<ALakesideCharacter> OwnerCharacter;

	TWeakObjectPtr<AActor> FocusedActor;
	FText CurrentPrompt;
	bool bHadPrompt = false;
};
