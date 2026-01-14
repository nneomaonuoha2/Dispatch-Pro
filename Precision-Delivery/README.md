# Autonomous Fleet Delivery System

A decentralized logistics platform built on the Stacks blockchain that coordinates autonomous vehicle deliveries with smart escrow, real-time tracking, and trustless payment settlement.

## Overview

This smart contract enables a fully decentralized delivery network where autonomous vehicles (drones, trucks, and robots) can be registered, assigned delivery routes, and automatically compensated upon successful delivery completion. The system uses blockchain-based escrow to ensure secure payments and maintains comprehensive tracking of all packages, vehicles, and routes.

## Features

### Core Functionality

- **Package Management**: Create, track, and manage delivery orders with detailed metadata
- **Vehicle Registry**: Register and manage autonomous delivery vehicles with real-time location tracking
- **Route Planning**: Create optimized delivery routes with multiple waypoints and package assignments
- **Smart Escrow**: Automatic payment holding and release upon delivery confirmation
- **Multi-Vehicle Support**: Support for drones, trucks, and delivery robots
- **Real-time Tracking**: Update vehicle locations and package statuses throughout delivery lifecycle

### Payment System

- Automatic fee calculation based on distance, weight, and priority
- Insurance premium calculation based on declared package value
- Platform fee management with configurable percentage
- Escrow-based payment protection for all parties
- Automatic operator compensation upon delivery completion

### Analytics and Reporting

- Daily metrics tracking for packages, deliveries, and revenue
- Customer and operator profile management
- Platform-wide statistics and success rate tracking
- Vehicle performance monitoring

## Contract Architecture

### Data Structures

#### Packages
Tracks all delivery orders with complete lifecycle information including sender, recipient, locations, dimensions, weight, value, fees, and status progression.

#### Vehicles
Maintains registry of autonomous delivery vehicles with type, location, capacity, battery level, operator, and performance metrics.

#### Routes
Stores planned delivery routes with vehicle assignments, package lists, waypoints, distance calculations, and execution timestamps.

#### Payment Escrow
Manages held funds for each package until delivery completion or refund.

#### Customer Accounts
Tracks user statistics including packages sent/received, reputation scores, and delivery preferences.

#### Operator Accounts
Maintains vehicle fleet ownership, earnings, delivery statistics, and performance ratings for vehicle operators.

## Package Lifecycle

1. **Pending**: Package created and payment escrowed
2. **Collected**: Vehicle has picked up the package
3. **In Transit**: Package is being transported
4. **Delivering**: Final delivery stage
5. **Delivered**: Successfully delivered, payment released
6. **Failed**: Delivery attempt unsuccessful
7. **Cancelled**: Order cancelled, funds refunded

## Public Functions

### For Customers

**create-package**
```clarity
(create-package recipient pickup-coords dropoff-coords weight dims value pickup-by deliver-by instructions)
```
Creates a new delivery order. Automatically calculates fees and escrows payment.

**set-delivery-preferences**
```clarity
(set-delivery-preferences window notifications)
```
Configure delivery time windows and notification preferences.

### For Vehicle Operators

**register-vehicle** (Admin only)
```clarity
(register-vehicle veh-type location capacity operator)
```
Registers a new autonomous vehicle in the fleet.

**update-vehicle-location**
```clarity
(update-vehicle-location veh-id new-location)
```
Updates the real-time location of a vehicle.

**update-vehicle-state**
```clarity
(update-vehicle-state veh-id new-status battery)
```
Updates vehicle operational status and battery level.

**create-route**
```clarity
(create-route veh-id pkg-list waypoint-list)
```
Plans a new delivery route with multiple packages and waypoints.

**start-route**
```clarity
(start-route route-id)
```
Initiates route execution and marks packages as collected.

**complete-route**
```clarity
(complete-route route-id)
```
Marks route as completed and updates vehicle availability.

**schedule-maintenance**
```clarity
(schedule-maintenance veh-id)
```
Takes a vehicle offline for maintenance.

**complete-maintenance**
```clarity
(complete-maintenance veh-id)
```
Returns a vehicle to operational status after maintenance.

### Administrative Functions

**update-package-status**
```clarity
(update-package-status pkg-id new-status)
```
Updates the delivery status of a package. Triggers payment release when marked as delivered.

**set-platform-fee**
```clarity
(set-platform-fee new-fee)
```
Adjusts the platform fee percentage (max 10%).

**cancel-route**
```clarity
(cancel-route route-id)
```
Cancels a planned or active route and frees the assigned vehicle.

**refund-package**
```clarity
(refund-package pkg-id)
```
Returns escrowed funds to sender and cancels the package.

**withdraw-earnings**
```clarity
(withdraw-earnings amount)
```
Allows contract owner to withdraw accumulated platform fees.

**record-daily-metrics**
```clarity
(record-daily-metrics date created delivered revenue avg-time)
```
Records daily operational statistics for analytics.

**batch-update-locations**
```clarity
(batch-update-locations updates)
```
Updates multiple vehicle locations in a single transaction.

## Read-Only Functions

**get-package**
Returns complete package details by ID.

**get-vehicle**
Returns vehicle information by ID.

**get-route**
Returns route details by ID.

**get-customer-profile**
Returns customer account statistics and preferences.

**get-operator-profile**
Returns operator account details including fleet and earnings.

**get-escrow-status**
Returns payment escrow information for a package.

**get-platform-stats**
Returns overall platform statistics and counters.

**estimate-delivery**
Calculates delivery cost estimate based on pickup/dropoff locations, weight, and priority.

**get-daily-metrics**
Returns analytics for a specific date.

**get-aggregate-stats**
Returns comprehensive platform statistics.

**find-vehicles-near**
Finds available vehicles within a specified radius of a location.

**check-vehicle-available**
Checks if a specific vehicle is available and within range.

**get-packages-by-status**
Lists packages with a specific status.

**check-package-status**
Verifies if a package has a specific status.

**get-customer-activity**
Returns customer activity summary.

**is-package-sender / is-package-recipient**
Verifies customer relationship to a package.

## Fee Structure

### Delivery Fee Calculation
- Base distance cost: distance × 10 micro-STX
- Base weight cost: weight (grams) × 5 micro-STX
- Priority multiplier: 100% + (priority × 50%)
- Formula: ((distance_cost + weight_cost) × priority_multiplier) / 100

### Insurance Premium
- 2% of declared package value
- Formula: (declared_value × 200) / 10000

### Platform Fee
- Default: 2.5% of delivery fee
- Configurable by contract owner (max 10%)
- Deducted from operator payment

## Security Features

- Access control for package, vehicle, and route operations
- Escrow protection prevents double-spending
- Payment only released upon confirmed delivery
- Validation of all coordinates, weights, and dimensions
- Prevention of self-delivery (sender cannot be recipient)
- Authorization checks for all state-changing operations

## Validation Rules

### Coordinates
- Latitude: -1,000,000 to 1,000,000
- Longitude: -1,000,000 to 1,000,000

### Package Constraints
- Weight: 1 to 100,000 grams
- Dimensions: Each dimension 1 to 10,000 units
- Declared value: 1 to 1,000,000,000 micro-STX
- Instructions: Maximum 256 ASCII characters

### Time Requirements
- Pickup deadline must be in the future
- Delivery deadline must be after pickup deadline

### Vehicle Constraints
- Battery level: 0-100%
- Status codes: 0 (available), 1 (busy), 2 (maintenance), 3 (offline)
- Maximum fleet size per operator: 10 vehicles

### Route Constraints
- Maximum 50 packages per route
- Maximum 50 waypoints per route

## Error Codes

- 100: Unauthorized access
- 101: Package not found
- 102: Invalid status transition
- 103: Insufficient payment funds
- 104: Duplicate transaction
- 105: Invalid coordinates
- 106: Vehicle unavailable
- 107: Vehicle not registered
- 108: Route not found
- 109: Invalid capacity
- 110: Deadline expired
- 111: Invalid parameters
- 112: Amount too large
- 113: Invalid dimensions

## Usage Examples

### Creating a Package
```clarity
(contract-call? .delivery-system create-package
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; recipient
  { lat: 374218, lon: -1220436 }  ;; pickup coords (San Francisco)
  { lat: 407374, lon: -740060 }   ;; dropoff coords (New York)
  5000                             ;; weight in grams
  { length: u30, width: u20, height: u15 }  ;; dimensions
  u10000000                        ;; declared value (10 STX)
  (+ block-height u144)            ;; pickup deadline (1 day)
  (+ block-height u1008)           ;; delivery deadline (1 week)
  "Handle with care"               ;; instructions
)
```

### Registering a Vehicle
```clarity
(contract-call? .delivery-system register-vehicle
  u0                              ;; vehicle type (drone)
  { lat: 374218, lon: -1220436 } ;; initial location
  u50000                          ;; capacity (50kg)
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; operator
)
```

### Creating a Route
```clarity
(contract-call? .delivery-system create-route
  u1                              ;; vehicle ID
  (list u1 u2 u3)                ;; package IDs
  (list 
    { lat: 374218, lon: -1220436 }
    { lat: 377000, lon: -1221000 }
    { lat: 380000, lon: -1222000 }
  )
)
```