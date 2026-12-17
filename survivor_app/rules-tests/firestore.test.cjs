const { test, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');

const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const {
  doc, getDoc, setDoc, updateDoc, deleteDoc
} = require('firebase/firestore');

let env;

const profile = {
  name: 'Test Student',
  email: 'student@example.com',
  role: 'user',
  defaultDestination: 'Kadıköy',
  notifications: true
};

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-survivor',
    firestore: {
      rules: fs.readFileSync('firestore.rules', 'utf8')
    }
  });
});

after(async () => {
  if (env) await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async context => {
    const db = context.firestore();

    await setDoc(doc(db, 'users/student'), profile);
    await setDoc(doc(db, 'users/admin'), {
      ...profile,
      role: 'admin',
      email: 'admin@example.com'
    });
    await setDoc(doc(db, 'menus/menu1'), { name: 'Lunch' });
    await setDoc(doc(db, 'routes/route1'), { name: 'KM18' });
  });
});

function user() {
  return env.authenticatedContext('student', {
    email: 'student@example.com'
  }).firestore();
}

function admin() {
  return env.authenticatedContext('admin', {
    email: 'admin@example.com'
  }).firestore();
}

function guest() {
  return env.unauthenticatedContext().firestore();
}

test('01 - User can read own profile', async () => {
  await assertSucceeds(getDoc(doc(user(), 'users/student')));
});

test('02 - User cannot read another profile', async () => {
  await assertFails(getDoc(doc(user(), 'users/admin')));
});

test('03 - Guest cannot read profiles', async () => {
  await assertFails(getDoc(doc(guest(), 'users/student')));
});

test('04 - User can update own name', async () => {
  await assertSucceeds(updateDoc(doc(user(), 'users/student'), {
    name: 'Updated Student'
  }));
});

test('05 - User cannot become admin', async () => {
  await assertFails(updateDoc(doc(user(), 'users/student'), {
    role: 'admin'
  }));
});

test('06 - User cannot change profile email', async () => {
  await assertFails(updateDoc(doc(user(), 'users/student'), {
    email: 'other@example.com'
  }));
});

test('07 - User cannot delete own profile', async () => {
  await assertFails(deleteDoc(doc(user(), 'users/student')));
});

test('08 - New user can create own profile', async () => {
  const db = env.authenticatedContext('newuser', {
    email: 'new@example.com'
  }).firestore();

  await assertSucceeds(setDoc(doc(db, 'users/newuser'), {
    ...profile,
    email: 'new@example.com'
  }));
});

test('09 - New user cannot register as admin', async () => {
  const db = env.authenticatedContext('newuser', {
    email: 'new@example.com'
  }).firestore();

  await assertFails(setDoc(doc(db, 'users/newuser'), {
    ...profile,
    email: 'new@example.com',
    role: 'admin'
  }));
});

test('10 - Signed-in user can read menus', async () => {
  await assertSucceeds(getDoc(doc(user(), 'menus/menu1')));
});

test('11 - Signed-in user can read routes', async () => {
  await assertSucceeds(getDoc(doc(user(), 'routes/route1')));
});

test('12 - Normal user cannot write menus', async () => {
  await assertFails(setDoc(doc(user(), 'menus/menu2'), {
    name: 'Unauthorized'
  }));
});

test('13 - Normal user cannot write routes', async () => {
  await assertFails(setDoc(doc(user(), 'routes/route2'), {
    name: 'Unauthorized'
  }));
});

test('14 - Admin can write menus', async () => {
  await assertSucceeds(setDoc(doc(admin(), 'menus/menu2'), {
    name: 'Dinner'
  }));
});

test('15 - Admin can write routes', async () => {
  await assertSucceeds(setDoc(doc(admin(), 'routes/route2'), {
    name: 'Shuttle'
  }));
});

test('16 - Guest cannot read menus or routes', async () => {
  await assertFails(getDoc(doc(guest(), 'menus/menu1')));
  await assertFails(getDoc(doc(guest(), 'routes/route1')));
});

const favourite = {
  id: 'meal:soup',
  kind: 'meal',
  title: 'Mercimek · Yemekhane',
  subtitle: 'Bugün var!',
  highlight: true,
  category: 'Çorba'
};

test('17 - User can write own favourites', async () => {
  await assertSucceeds(setDoc(
    doc(user(), 'users/student/favourites/meal:soup'),
    favourite
  ));
});

test('18 - User cannot write another user\'s favourites', async () => {
  await assertFails(setDoc(
    doc(user(), 'users/admin/favourites/meal:soup'),
    favourite
  ));
});

test('19 - User can add own route favourite', async () => {
  await assertSucceeds(updateDoc(doc(user(), 'users/student'), {
    'favourites.routes': ['KM18']
  }));
});

test('20 - User can remove own route favourite', async () => {
  const ref = doc(user(), 'users/student');

  await assertSucceeds(updateDoc(ref, {
    'favourites.routes': ['KM18']
  }));

  await assertSucceeds(updateDoc(ref, {
    'favourites.routes': []
  }));
});

test('21 - User cannot modify another user route favourites', async () => {
  await assertFails(updateDoc(doc(user(), 'users/admin'), {
    'favourites.routes': ['KM18']
  }));
});

test('22 - Route favourites must be a list', async () => {
  await assertFails(updateDoc(doc(user(), 'users/student'), {
    'favourites.routes': 'KM18'
  }));
});

test('23 - Favourites cannot contain unexpected fields', async () => {
  await assertFails(updateDoc(doc(user(), 'users/student'), {
    favourites: {
      routes: ['KM18'],
      unexpected: true
    }
  }));
});

test('24 - Favourites update cannot escalate role', async () => {
  await assertFails(updateDoc(doc(user(), 'users/student'), {
    'favourites.routes': ['KM18'],
    role: 'admin'
  }));
});

test('25 - Guest cannot update route favourites', async () => {
  await assertFails(updateDoc(doc(guest(), 'users/student'), {
    'favourites.routes': ['KM18']
  }));
});

test('26 - Favourites update cannot change email', async () => {
  await assertFails(updateDoc(doc(user(), 'users/student'), {
    'favourites.routes': ['KM18'],
    email: 'other@example.com'
  }));
});
