// api.js connects the web pages to the backend.
//
// USE_MOCK = true  : use the sample data in this file
// USE_MOCK = false : use the real backend
//
// What the backend needs to provide:
//   GET  /api/offers       list of food offers (Find Food page)
//   GET  /api/sites        list of partner sites (Claim Food dropdown)
//   POST /api/allocations  save a claim, send back its ID
//
// If something goes wrong, the backend should send { error: "message" }.

const USE_MOCK = false;
const API_BASE = "";

// ---------- real API ----------
async function request(path, options = {}) {
  let res;
  try {
    res = await fetch(API_BASE + path, {
      headers: { "Content-Type": "application/json" },
      ...options,
    });
  } catch {
    throw new Error("Cannot reach the server. Is the backend running?");
  }
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error || `Request failed (${res.status})`);
  return data;
}

// ---------- mock data (copied from 02_data.sql) ----------
// date n days
const day = (n) => {
  const d = new Date();
  d.setDate(d.getDate() + n);
  const pad = (x) => String(x).padStart(2, "0");
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
};

const mockSites = [
  { site_id: 1, site_name: "Hope Shelter" },
  { site_id: 2, site_name: "Community Center" },
  { site_id: 3, site_name: "Food Bank" },
  { site_id: 4, site_name: "Senior Support Center" },
  { site_id: 5, site_name: "Youth Outreach Center" },
];

// [id, donor, food, type, qty, allocated, donated(+days), use_by(+days)]
const mockOffers = [
  [1, "Fresh Market", "Apples", "Produce", 80, 70, 0, 5],
  [2, "Fresh Market", "Bread", "Bakery", 50, 50, 0, 10],
  [3, "Green Valley Farms", "Canned Beans", "Canned Goods", 60, 50, -8, -3],
  [4, "Green Valley Farms", "Milk", "Dairy", 200, 200, -1, 2],
  [5, "City Bakery", "Rice", "Grains", 75, 0, 0, 20],
  [6, "City Bakery", "Chicken", "Meat", 120, 100, -1, 7],
  [7, "Harvest Grocery", "Apples", "Produce", 40, 40, 0, 14],
  [8, "Harvest Grocery", "Rice", "Grains", 150, 125, 0, 30],
  [9, "Community Kitchen", "Chicken", "Meat", 90, 90, -1, 1],
  [10, "Community Kitchen", "Milk", "Dairy", 110, 90, -5, -1],
  [11, "Fresh Market", "Bread", "Bakery", 45, 20, 0, 6],
  [12, "Green Valley Farms", "Canned Beans", "Canned Goods", 130, 130, 0, 9],
  [13, "City Bakery", "Rice", "Grains", 70, 40, 0, 25],
  [14, "Green Valley Farms", "Chicken", "Meat", 300, 250, 0, 3],
  [15, "Harvest Grocery", "Milk", "Dairy", 55, 55, 0, 12],
].map(([id, donor, food, type, qty, alloc, don, use]) => ({
  food_offer_id: id, donor_name: donor, food_name: food, food_type: type,
  offer_quantity: qty, remaining_quantity: qty - alloc,
  donation_date: day(don), use_by_date: day(use),
}));

// existing claims
const mockClaims = new Set([
  "1-1","1-2","2-3","3-1","3-2","4-1","4-2","4-3","6-1","6-4","7-2","8-3",
  "8-5","9-4","10-1","10-2","11-5","12-1","12-3","13-4","14-1","14-2","15-5",
]);
let mockNextId = 24;

const wait = () => new Promise((r) => setTimeout(r, 400));

function apiError(status, message) {
  const e = new Error(message);
  e.status = status;
  return e;
}

// ---------- functions the screens call ----------
async function getOffers({ search = "", type = "" } = {}) {
  if (!USE_MOCK) {
    const q = new URLSearchParams({ search, type });
    return request(`/offers?${q}`);
  }
  await wait();
  const today = day(0);
  const s = search.trim().toLowerCase();
  return mockOffers
    .filter((o) => o.use_by_date >= today)
    .filter((o) => !type || o.food_type === type)
    .filter((o) => !s || o.food_name.toLowerCase().includes(s) ||
                         o.donor_name.toLowerCase().includes(s))
    .sort((a, b) => a.use_by_date.localeCompare(b.use_by_date) ||
                    a.food_offer_id - b.food_offer_id);
}

async function getSites() {
  if (!USE_MOCK) return request("/sites");
  await wait();
  return mockSites;
}

async function createAllocation({ food_offer_id, site_id, allocate_quantity }) {
  if (!USE_MOCK) {
    const data = await request("/allocations", {
      method: "POST",
      body: JSON.stringify({ food_offer_id, site_id, allocate_quantity }),
    });
    return data.allocation;
  }
  await wait();
  const offer = mockOffers.find((o) => o.food_offer_id === food_offer_id);
  if (!offer) throw apiError(404, `Food offer #${food_offer_id} was not found.`);
  if (!mockSites.some((s) => s.site_id === site_id))
    throw apiError(404, `Partner site #${site_id} was not found.`);
  if (mockClaims.has(`${food_offer_id}-${site_id}`))
    throw apiError(409, "This site has already claimed this offer.");
  if (allocate_quantity > offer.remaining_quantity)
    throw apiError(409, `Only ${offer.remaining_quantity} units are left on this offer.`);

  mockClaims.add(`${food_offer_id}-${site_id}`);
  offer.remaining_quantity -= allocate_quantity;
  return {
    allocation_id: mockNextId++, food_offer_id, site_id, allocate_quantity,
    remaining_quantity: offer.remaining_quantity,
  };
}
