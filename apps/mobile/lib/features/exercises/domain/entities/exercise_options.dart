/// Canonical filter/form values, shared by the picker, the Library tab,
/// and the create/edit custom-exercise sheet — one source of truth instead
/// of three copies of the same chip labels drifting apart.
library;

const muscleGroups = [
  'Chest',
  'Back',
  'Shoulders',
  'Legs',
  'Biceps',
  'Triceps',
  'Core',
];

/// Barbell/Dumbbell/Machine/Cable/Bodyweight — enough to describe every
/// seeded exercise accurately without inventing categories nothing uses.
const equipmentOptions = [
  'Barbell',
  'Dumbbell',
  'Machine',
  'Cable',
  'Bodyweight',
];

/// Compound vs. isolation, not "Strength/Cardio/Mobility": the logger only
/// tracks weight × reps, so a category implying duration/distance-based
/// logging would lead users into exercises they can't actually log yet.
/// See ARCHITECTURE.md's Phase 4 section.
const movementTypes = ['Compound', 'Isolation'];
