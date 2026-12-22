#include "Interaction/LakesideSeatActor.h"
#include "Components/BoxComponent.h"
#include "Components/SceneComponent.h"
#include "Player/LakesideCharacter.h"

ALakesideSeatActor::ALakesideSeatActor()
{
	PrimaryActorTick.bCanEverTick = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);

	InteractBox = CreateDefaultSubobject<UBoxComponent>(TEXT("InteractBox"));
	InteractBox->SetupAttachment(SceneRoot);
	InteractBox->SetBoxExtent(FVector(55.0f, 110.0f, 45.0f));
	InteractBox->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
	InteractBox->SetCollisionResponseToAllChannels(ECR_Ignore);
	InteractBox->SetCollisionResponseToChannel(ECC_Visibility, ECR_Block);

	SitEyeAnchor = CreateDefaultSubobject<USceneComponent>(TEXT("SitEyeAnchor"));
	SitEyeAnchor->SetupAttachment(SceneRoot);
	SitEyeAnchor->SetRelativeLocation(FVector(0.0f, 0.0f, 118.0f));

	StandAnchor = CreateDefaultSubobject<USceneComponent>(TEXT("StandAnchor"));
	StandAnchor->SetupAttachment(SceneRoot);
	StandAnchor->SetRelativeLocation(FVector(85.0f, 0.0f, 88.0f));

	SitPromptText = FText::FromString(TEXT("E 坐下观景"));
	StandPromptText = FText::FromString(TEXT("E 起身"));
}

FText ALakesideSeatActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	if (IsValid(Interactor) && Interactor->GetCurrentSeat() == this)
	{
		return StandPromptText;
	}
	return SitPromptText;
}

bool ALakesideSeatActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	return IsValid(Interactor);
}

void ALakesideSeatActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	if (!IsValid(Interactor))
	{
		return;
	}
	Interactor->ToggleSeat(this);
}

FTransform ALakesideSeatActor::GetSitCameraTransform() const
{
	return SitEyeAnchor ? SitEyeAnchor->GetComponentTransform() : GetActorTransform();
}

FVector ALakesideSeatActor::GetStandLocation() const
{
	return StandAnchor ? StandAnchor->GetComponentLocation() : GetActorLocation();
}
