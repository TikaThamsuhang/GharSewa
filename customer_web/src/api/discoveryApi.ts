import axios from 'axios';

const API_BASE_URL =
  import.meta.env.VITE_API_BASE_URL || 'http://127.0.0.1:8000/api/v1';

const publicClient = axios.create({
  baseURL: API_BASE_URL,
  timeout: 12000,
  headers: { 'Content-Type': 'application/json' },
});

export interface ServiceCategory {
  id: string;
  name: string;
  slug: string;
  description: string;
  icon: string;
  display_order: number;
}

export interface ServiceItem {
  id: string;
  category_id: string;
  category_name: string;
  category_slug: string;
  name: string;
  slug: string;
  description: string;
}

export interface TechnicianOffering {
  id: string;
  service_id: string;
  service_name: string;
  category_name: string;
  category_slug: string;
  description: string;
  min_price: string | null;
  max_price: string | null;
  is_active: boolean;
}

export interface TechnicianServiceArea {
  id: string;
  city: string;
  district: string;
  ward_number: number | null;
  is_active: boolean;
}

export interface PublicTechnician {
  id: string;
  full_name: string;
  profile_photo: string | null;
  bio: string;
  years_experience: number;
  is_verified: boolean;
  is_available: boolean;
  average_rating: string;
  total_reviews: number;
  services: TechnicianOffering[];
  service_areas: TechnicianServiceArea[];
}

interface ApiEnvelope<T> {
  success: boolean;
  data: T;
  error?: { message?: string };
}

export const discoveryApi = {
  async getCategories(): Promise<ServiceCategory[]> {
    const resp = await publicClient.get<ApiEnvelope<ServiceCategory[]>>(
      '/services/categories/',
    );
    return resp.data.data;
  },

  async getServices(params?: {
    category?: string;
    search?: string;
  }): Promise<ServiceItem[]> {
    const resp = await publicClient.get<ApiEnvelope<ServiceItem[]>>('/services/', {
      params,
    });
    return resp.data.data;
  },

  async getTechnicians(params?: {
    category?: string;
    service?: string;
    search?: string;
    city?: string;
    is_available?: boolean;
  }): Promise<PublicTechnician[]> {
    const resp = await publicClient.get<ApiEnvelope<PublicTechnician[]>>(
      '/technicians/',
      { params },
    );
    return resp.data.data;
  },
};

export function extractApiError(err: unknown): string {
  if (axios.isAxiosError(err)) {
    const payload = err.response?.data as ApiEnvelope<unknown> | undefined;
    if (payload?.error?.message) return payload.error.message;
    if (!err.response) {
      return 'Unable to reach GHARSEWA servers. Please check your connection and try again.';
    }
    return `Server error (${err.response.status}).`;
  }
  return err instanceof Error ? err.message : 'Something went wrong.';
}
