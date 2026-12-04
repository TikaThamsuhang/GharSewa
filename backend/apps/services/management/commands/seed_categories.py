"""Management command to idempotently seed the 9 initial Ghorahi service categories."""
from django.core.management.base import BaseCommand
from django.db import transaction

from apps.services.models import Service, ServiceCategory

INITIAL_CATALOG = [
    (
        "Plumbing",
        "Pipe repairs, tap & sanitary installations, water tank & drainage maintenance.",
        ["Tap & Mixer Repair", "Pipe Leak Repair", "Water Tank Cleaning & Plumbing", "Bathroom Sanitary Fitting"],
    ),
    (
        "Electrical Services",
        "Wiring, MCB/breaker repairs, inverter installation, switches, and lighting.",
        ["House Wiring & Fault Repair", "Inverter & Battery Setup", "Switchboard & MCB Repair", "Fan & Light Installation"],
    ),
    (
        "Home Appliance Repair",
        "Repair and servicing of household appliances such as washing machines, geysers, and microwaves.",
        ["Washing Machine Repair", "Water Geyser Repair", "Microwave & Mixer Repair"],
    ),
    (
        "AC & Refrigerator Technicians",
        "AC installation, gas refilling, servicing, and refrigerator cooling repair.",
        ["AC Servicing & Cleaning", "AC Gas Refill & Repair", "Refrigerator Repair"],
    ),
    (
        "Water Pump & Motor Repair",
        "Submersible and surface water pump installation, motor rewinding, and pressure issues.",
        ["Water Motor Repair & Rewinding", "Water Pump Installation", "Submersible Pump Servicing"],
    ),
    (
        "Carpentry",
        "Door, window, lock, cupboard, and custom household furniture repair.",
        ["Door & Lock Repair", "Furniture & Wardrobe Repair", "Window Frame Fixing"],
    ),
    (
        "Painting",
        "Interior and exterior house painting, damp-proofing, and wall putty work.",
        ["Interior Room Painting", "Exterior Wall Painting", "Damp Proofing & Putty"],
    ),
    (
        "General Home Maintenance",
        "Minor masonry, tile fixing, waterproofing, and everyday household handyman tasks.",
        ["General Handyman Visit", "Tile & Grout Repair", "Roof Waterproofing"],
    ),
    (
        "Cleaning Services",
        "Deep home cleaning, kitchen/bathroom sanitization, and overhead tank cleaning.",
        ["Full Home Deep Cleaning", "Kitchen & Bathroom Cleaning", "Overhead Water Tank Cleaning"],
    ),
]


class Command(BaseCommand):
    help = "Seed the 9 initial GHARSEWA service categories and starter services."

    @transaction.atomic
    def handle(self, *args, **options):
        created_categories = 0
        created_services = 0

        for order, (cat_name, cat_desc, service_names) in enumerate(INITIAL_CATALOG, start=1):
            category, cat_created = ServiceCategory.objects.get_or_create(
                name=cat_name,
                defaults={
                    "description": cat_desc,
                    "display_order": order,
                    "is_active": True,
                },
            )
            if cat_created:
                created_categories += 1

            for svc_name in service_names:
                _, svc_created = Service.objects.get_or_create(
                    category=category,
                    name=svc_name,
                    defaults={"is_active": True},
                )
                if svc_created:
                    created_services += 1

        self.stdout.write(
            self.style.SUCCESS(
                f"Seed complete: {created_categories} categories and {created_services} services created."
            )
        )
