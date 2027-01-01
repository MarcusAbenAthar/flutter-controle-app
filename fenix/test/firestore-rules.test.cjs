const fs = require('node:fs');
const { after, before, beforeEach, test } = require('node:test');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const { doc, setDoc, deleteDoc, getDoc } = require('firebase/firestore');

let env;
const projectId = 'demo-controle-fenix';

before(async () => {
  env = await initializeTestEnvironment({
    projectId,
    firestore: {
      rules: fs.readFileSync('firebase/firestore.rules', 'utf8'),
    },
  });
});

beforeEach(async () => env.clearFirestore());
after(async () => env.cleanup());

test('isolates every user from another UID', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  const bob = env.authenticatedContext('bob').firestore();
  await assertSucceeds(setDoc(doc(alice, 'usuarios/alice/lancamentos/2027-01-01'), {
    schemaVersion: 1,
    date: '2027-01-01',
    appGrossCents: 12000,
    privateAndBonusIncomeCents: 0,
    fuelExpenseCents: 3000,
    foodExpenseCents: 0,
    otherExpenseCents: 0,
    odometerDistanceMeters: 100000,
    appTripDistanceMeters: 40000,
    manualDistance: false,
  }));
  await assertFails(getDoc(doc(bob, 'usuarios/alice/lancamentos/2027-01-01')));
});

test('rejects unknown fields and malformed money values', async () => {
  const db = env.authenticatedContext('alice').firestore();
  const path = doc(db, 'usuarios/alice/lancamentos/2027-01-01');
  const valid = {
    schemaVersion: 1,
    date: '2027-01-01',
    appGrossCents: 12000,
    privateAndBonusIncomeCents: 0,
    fuelExpenseCents: 3000,
    foodExpenseCents: 0,
    otherExpenseCents: 0,
    odometerDistanceMeters: 100000,
    appTripDistanceMeters: 40000,
    manualDistance: false,
  };
  await assertFails(setDoc(path, { ...valid, admin: true }));
  await assertFails(setDoc(path, { ...valid, appGrossCents: -1 }));
  await assertFails(setDoc(path, { ...valid, appGrossCents: 12.5 }));
});

test('accepts a valid driver settings document with an optional per-minute rate', async () => {
  const db = env.authenticatedContext('alice').firestore();
  await assertSucceeds(setDoc(doc(db, 'usuarios/alice/config/motorista'), {
    schemaVersion: 1,
    vehicleCostPerWeekCents: 93500,
    distanceBudgetPerWeekMeters: 1500000,
    fuelPricePerLitreCents: 370,
    consumptionMilliKmPerLitre: 10000,
    dailyNetTargetCents: 30000,
    vehiclePaymentWeekday: 1,
    valuePerMinuteCents: 50,
  }));
});

test('allows a valid closing and rejects an invalid driver settings document', async () => {
  const db = env.authenticatedContext('alice').firestore();
  await assertSucceeds(setDoc(
    doc(db, 'usuarios/alice/fechamentos/2027-01-01'),
    {
      schemaVersion: 2,
      date: '2027-01-01',
      finalOdometerMeters: 120000,
      confirmedAppGrossCents: 25000,
      confirmedPrivateGrossCents: 9000,
      manualAdditionalIncomeCents: 0,
      expensesCents: 5000,
      rideCount: 8,
      totalRideDistanceMeters: 30000,
      appTripDistanceMeters: 20000,
    },
  ));
  await assertFails(setDoc(doc(db, 'usuarios/alice/config/motorista'), {
    schemaVersion: 1,
    vehicleCostPerWeekCents: 90000,
    distanceBudgetPerWeekMeters: 0,
    fuelPricePerLitreCents: 500,
    consumptionMilliKmPerLitre: 10000,
    dailyNetTargetCents: 50000,
    vehiclePaymentWeekday: 3,
  }));
});

test('schema 3 closing requires a positive initial reading below final reading', async () => {
  const db = env.authenticatedContext('alice').firestore();
  const path = doc(db, 'usuarios/alice/fechamentos/2027-01-02');
  const valid = {
    schemaVersion: 3,
    date: '2027-01-02',
    initialOdometerMeters: 120000,
    finalOdometerMeters: 152345,
    confirmedAppGrossCents: 25000,
    confirmedPrivateGrossCents: 9000,
    manualAdditionalIncomeCents: 0,
    expensesCents: 5000,
    rideCount: 8,
    totalRideDistanceMeters: 30000,
    appTripDistanceMeters: 20000,
  };

  await assertSucceeds(setDoc(path, valid));
  await assertFails(setDoc(doc(db, 'usuarios/alice/fechamentos/2027-01-03'), {
    ...valid,
    date: '2027-01-03',
    initialOdometerMeters: 0,
  }));
  await assertFails(setDoc(doc(db, 'usuarios/alice/fechamentos/2027-01-04'), {
    ...valid,
    date: '2027-01-04',
    finalOdometerMeters: 120000,
  }));
  await assertFails(setDoc(doc(db, 'usuarios/alice/fechamentos/2027-01-05'), {
    ...valid,
    date: '2027-01-05',
    finalOdometerMeters: 119999,
  }));
});

test('daily closing is immutable after finalization', async () => {
  const db = env.authenticatedContext('alice').firestore();
  const path = doc(db, 'usuarios/alice/fechamentos/2027-01-01');
  await assertSucceeds(setDoc(path, {
    schemaVersion: 2,
    date: '2027-01-01',
    finalOdometerMeters: 120000,
    confirmedAppGrossCents: 25000,
    confirmedPrivateGrossCents: 9000,
    manualAdditionalIncomeCents: 0,
    expensesCents: 5000,
    rideCount: 8,
    totalRideDistanceMeters: 30000,
    appTripDistanceMeters: 20000,
  }));
  await assertFails(setDoc(path, {
    schemaVersion: 2,
    date: '2027-01-01',
    finalOdometerMeters: 120000,
    confirmedAppGrossCents: 26000,
    confirmedPrivateGrossCents: 9000,
    manualAdditionalIncomeCents: 0,
    expensesCents: 5000,
    rideCount: 8,
    totalRideDistanceMeters: 30000,
    appTripDistanceMeters: 20000,
  }));
});

test('only the owner can delete a record', async () => {
  const owner = env.authenticatedContext('alice').firestore();
  const stranger = env.authenticatedContext('bob').firestore();
  const path = doc(owner, 'usuarios/alice/fechamentos/2027-01-01');
  await assertSucceeds(setDoc(path, {
    schemaVersion: 1,
    date: '2027-01-01',
    finalOdometerMeters: 120000,
    confirmedAppGrossCents: 25000,
    rideCount: 8,
  }));
  await assertFails(deleteDoc(doc(stranger, 'usuarios/alice/fechamentos/2027-01-01')));
  await assertSucceeds(deleteDoc(path));
});
