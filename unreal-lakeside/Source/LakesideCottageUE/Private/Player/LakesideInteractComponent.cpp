#include "Player/LakesideInteractComponent.h"
#include "Camera/CameraComponent.h"
#include "CollisionQueryParams.h"
#include "Engine/World.h"
#include "Interaction/LakesideInteractable.h"
#include "Interaction/LakesideSeatActor.h"
#include "Player/LakesideCharacter.h"

ULakesideInteractComponent::ULakesideInteractComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.TickInterval = 0.05f;
}

void ULakesideInteractComponent::BeginPlay()
{
	Super::BeginPlay();
	OwnerCharacter = Cast<ALakesideCharacter>(GetOwner());
}

void ULakesideInteractComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	UpdateFocus();
}

void ULakesideInteractComponent::UpdateFocus()
{
	if (!IsValid(OwnerCharacter))
	{
		SetPrompt(nullptr, FText::GetEmpty());
		return;
	}

	if (ALakesideSeatActor* Seat = OwnerCharacter->GetCurrentSeat())
	{
		const FText Prompt = ILakesideInteractable::Execute_GetInteractPrompt(Seat, OwnerCharacter);
		SetPrompt(Seat, Prompt);
		return;
	}

	UCameraComponent* Camera = OwnerCharacter->GetFirstPersonCamera();
	UWorld* World = GetWorld();
	if (!Camera || !World)
	{
		SetPrompt(nullptr, FText::GetEmpty());
		return;
	}

	const FVector Start = Camera->GetComponentLocation();
	const FVector End = Start + Camera->GetForwardVector() * InteractDistance;

	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesideInteract), false, OwnerCharacter);
	const bool bHit = World->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params);

	if (bHit && IsValid(Hit.GetActor()) && Hit.GetActor()->Implements<ULakesideInteractable>())
	{
		AActor* HitActor = Hit.GetActor();
		if (ILakesideInteractable::Execute_CanInteract(HitActor, OwnerCharacter))
		{
			const FText Prompt = ILakesideInteractable::Execute_GetInteractPrompt(HitActor, OwnerCharacter);
			SetPrompt(HitActor, Prompt);
			return;
		}
	}

	SetPrompt(nullptr, FText::GetEmpty());
}

bool ULakesideInteractComponent::TryInteract()
{
	if (!IsValid(OwnerCharacter))
	{
		return false;
	}

	// Re-run focus immediately so quick look + press E always resolves the current target.
	UpdateFocus();

	AActor* Target = FocusedActor.Get();
	if (!IsValid(Target) || !Target->Implements<ULakesideInteractable>())
	{
		return false;
	}

	if (!ILakesideInteractable::Execute_CanInteract(Target, OwnerCharacter))
	{
		return false;
	}

	ILakesideInteractable::Execute_Interact(Target, OwnerCharacter);
	UpdateFocus();
	return true;
}

void ULakesideInteractComponent::SetPrompt(AActor* NewActor, const FText& NewPrompt)
{
	const bool bHasPrompt = IsValid(NewActor) && !NewPrompt.IsEmpty();
	if (FocusedActor.Get() == NewActor && bHadPrompt == bHasPrompt && CurrentPrompt.EqualTo(NewPrompt))
	{
		return;
	}

	FocusedActor = NewActor;
	bHadPrompt = bHasPrompt;
	CurrentPrompt = bHasPrompt ? NewPrompt : FText::GetEmpty();
	OnPromptChanged.Broadcast(bHadPrompt, CurrentPrompt);
}
